import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:pocket_studio/domain/project/movie_recap.dart';

/// Pure-Dart probe of local media metadata.
///
/// The default build has no ffprobe/FFmpeg binary, so for ISO-BMFF containers
/// (mp4/mov/m4v/3gp) we parse the box tree directly: `mvhd` gives duration,
/// `tkhd` gives frame size, `stsd` gives the codec fourcc. Non-BMFF containers
/// (mkv/webm/avi) import fine but report their metadata as unavailable — that
/// is surfaced honestly instead of guessed.
class MediaProbe {
  MediaProbe._();

  static const _supportedContainers = {'mp4', 'mov', 'm4v', '3gp'};

  static bool isSupportedContainer(String path) =>
      _supportedContainers.contains(path.split('.').last.toLowerCase());

  static Future<VideoMediaInfo> probeFile(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw ArgumentError('Media file not found: $path');
    }
    final ext = path.split('.').last.toLowerCase();
    if (!_supportedContainers.contains(ext)) {
      return VideoMediaInfo(
        durationMs: 0,
        width: 0,
        height: 0,
        container: ext,
        probeNote:
            'Non-ISO-BMFF container. Metadata extraction needs a real media '
            'backend (ffprobe) in this build.',
      );
    }
    final length = await file.length();
    final raf = await file.open();
    try {
      return await _probeRaf(raf, length, ext);
    } finally {
      await raf.close();
    }
  }

  static Future<VideoMediaInfo> _probeRaf(
    RandomAccessFile raf,
    int length,
    String ext,
  ) async {
    final durationMs = await _mvhdDuration(raf, length);
    final (width, height) = await _tkhdSize(raf, length);
    final codec = await _stsdCodec(raf, length);
    return VideoMediaInfo(
      durationMs: durationMs,
      width: width,
      height: height,
      codec: codec,
      container: ext,
      probeNote: durationMs > 0 ? null : 'Duration could not be probed.',
    );
  }

  // ---- box walking --------------------------------------------------------

  static Future<List<_Box>> _children(
    RandomAccessFile raf,
    int start,
    int end,
  ) async {
    final boxes = <_Box>[];
    var pos = start;
    while (pos + 8 <= end) {
      await raf.setPosition(pos);
      final head = await raf.read(8);
      if (head.length < 8) break;
      final bd = ByteData.sublistView(head);
      var size = bd.getUint32(0);
      var payload = pos + 8;
      if (size == 0) {
        size = end - pos;
      } else if (size == 1) {
        await raf.setPosition(pos + 8);
        final big = await raf.read(8);
        if (big.length < 8) break;
        size = ByteData.sublistView(big).getUint64(0).toInt();
        payload = pos + 16;
      }
      if (size < 8) break;
      String type;
      try {
        type = ascii.decode(head.sublist(4, 8));
      } on FormatException {
        // Unparseable box type: we've lost box alignment. Stop scanning this
        // container rather than fabricate a box.
        break;
      }
      boxes.add(
        _Box(type: type, start: pos, payload: payload, end: pos + size),
      );
      pos += size;
    }
    return boxes;
  }

  static Future<List<_Box>> _findTopBoxes(RandomAccessFile raf, int end) =>
      _children(raf, 0, end);

  /// Boxes whose payloads hold raw fields, not child boxes. Descending into
  /// them (e.g. a `tkhd` payload) would parse binary data as fake box headers.
  static const _leafBoxTypes = {
    'mdat',
    'ftyp',
    'free',
    'skip',
    'wide',
    'uuid',
    'mvhd',
    'tkhd',
    'mdhd',
    'hdlr',
    'vmhd',
    'smhd',
    'hmhd',
    'nmhd',
    'dinf',
    'dref',
    'durl',
    'stsd',
    'stts',
    'stss',
    'stsc',
    'stsz',
    'stco',
    'co64',
    'ctts',
    'elst',
    'sidx',
    'tfhd',
    'trun',
    'tfdt',
    'mfhd',
    'avcC',
    'hvcC',
    'esds',
    'btrt',
    'clap',
    'pasp',
    'colr',
    'fiel',
  };

  static Future<_Box?> _findDeep(
    RandomAccessFile raf,
    int start,
    int end,
    String target,
  ) async {
    final boxes = await _children(raf, start, end);
    for (final box in boxes) {
      if (box.type == target) return box;
      if (_leafBoxTypes.contains(box.type)) continue;
      if (box.end - box.payload >= 8) {
        final nested = await _findDeep(raf, box.payload, box.end, target);
        if (nested != null) return nested;
      }
    }
    return null;
  }

  static Future<int> _mvhdDuration(RandomAccessFile raf, int length) async {
    for (final box in await _findTopBoxes(raf, length)) {
      if (box.type != 'moov') continue;
      final mvhd = await _findDeep(raf, box.payload, box.end, 'mvhd');
      if (mvhd == null) continue;
      await raf.setPosition(mvhd.payload);
      final body = await raf.read(32);
      if (body.length < 20) continue;
      final bd = ByteData.sublistView(body);
      final version = bd.getUint8(0);
      if (version == 0) {
        final timescale = bd.getUint32(12);
        final duration = bd.getUint32(16);
        if (timescale <= 0) continue;
        return ((duration / timescale) * 1000).round();
      } else {
        if (body.length < 32) continue;
        final timescale = bd.getUint32(20);
        final b32 = ByteData.sublistView(body);
        final duration = b32.getUint32(24);
        if (timescale <= 0) continue;
        return ((duration / timescale) * 1000).round();
      }
    }
    return 0;
  }

  static Future<(int, int)> _tkhdSize(RandomAccessFile raf, int length) async {
    for (final box in await _findTopBoxes(raf, length)) {
      if (box.type != 'moov') continue;
      final traks = await _children(raf, box.payload, box.end);
      for (final trak in traks) {
        if (trak.type != 'trak') continue;
        final tkhd = await _findDeep(raf, trak.start, trak.end, 'tkhd');
        if (tkhd == null) continue;
        await raf.setPosition(tkhd.payload);
        final body = await raf.read(96);
        if (body.length < 88) continue;
        final bd = ByteData.sublistView(body);
        final version = bd.getUint8(0);
        // width/height fixed-point 16.16 sit right after the video matrix.
        final widthOffset = version == 1 ? 88 : 76;
        if (body.length < widthOffset + 8) continue;
        final width = bd.getUint32(widthOffset) >> 16;
        final height = bd.getUint32(widthOffset + 4) >> 16;
        if (width > 0 && height > 0) return (width, height);
      }
    }
    return (0, 0);
  }

  static Future<String?> _stsdCodec(RandomAccessFile raf, int length) async {
    for (final box in await _findTopBoxes(raf, length)) {
      if (box.type != 'moov') continue;
      final stsd = await _findDeep(raf, box.payload, box.end, 'stsd');
      if (stsd == null) continue;
      await raf.setPosition(stsd.payload);
      final body = await raf.read(24);
      if (body.length < 16) continue;
      final bd = ByteData.sublistView(body);
      final entryCount = bd.getUint32(4);
      if (entryCount < 1) continue;
      if (body.length < 16) continue;
      return ascii.decode(body.sublist(12, 16)).trim();
    }
    return null;
  }
}

class _Box {
  const _Box({
    required this.type,
    required this.start,
    required this.payload,
    required this.end,
  });

  final String type;
  final int start;
  final int payload;
  final int end;
}

/// Synthetic-box builder used only by tests.
class IsoBmffBuilder {
  IsoBmffBuilder._();

  static Uint8List buildTestFile({
    int timescale = 1000,
    int duration = 90000,
    int width = 1920,
    int height = 1080,
    String codec = 'avc1',
  }) {
    final bytes = BytesBuilder();
    final ftypPayload = Uint8List.fromList([
      ...ascii.encode('isom').toList(),
      ...[0, 0, 0, 0],
      ...ascii.encode('isom').toList(),
      ...ascii.encode('mp42').toList(),
    ]);
    bytes.add(_box('ftyp', ftypPayload));

    final moov = BytesBuilder();
    final mvhdPayload = Uint8List.fromList([
      0, 0, 0, 0, // version+flags
      0, 0, 0, 0, // creation
      0, 0, 0, 0, // modification
      ..._u32(timescale),
      ..._u32(duration),
    ]);
    moov.add(_box('mvhd', mvhdPayload));

    final trak = BytesBuilder();
    final tkhdPayload = Uint8List.fromList([
      0, 0, 0, 0, // version+flags
      0, 0, 0, 0, // creation
      0, 0, 0, 0, // modification
      ...[0, 0, 0, 1], // track id
      0, 0, 0, 0, // reserved
      0, 0, 0, 0, // duration
      ...List<int>.filled(8, 0), // reserved
      0, 0, // layer
      0, 0, // alternate group
      0, 0, // volume
      0, 0, // reserved
      ...List<int>.filled(36, 0), // matrix
      (width >> 8) & 0xFF, width & 0xFF, 0, 0,
      (height >> 8) & 0xFF, height & 0xFF, 0, 0,
    ]);
    trak.add(_box('tkhd', tkhdPayload));

    final stsdPayload = Uint8List.fromList([
      0, 0, 0, 0, // version+flags
      0, 0, 0, 1, // entry count
      0, 0, 0, 12, // sample entry size
      ...ascii.encode(codec).toList(),
      0, 0, 0, 0,
    ]);
    final stbl = BytesBuilder()..add(_box('stsd', stsdPayload));
    final minf = BytesBuilder()..add(_box('stbl', stbl.toBytes()));
    final mdia = BytesBuilder()..add(_box('minf', minf.toBytes()));
    trak.add(_box('mdia', mdia.toBytes()));

    moov.add(_box('trak', trak.toBytes()));
    bytes.add(_box('moov', moov.toBytes()));
    return bytes.toBytes();
  }

  static List<int> _u32(int v) => [
    (v >> 24) & 0xFF,
    (v >> 16) & 0xFF,
    (v >> 8) & 0xFF,
    v & 0xFF,
  ];

  static Uint8List _box(String type, Uint8List payload) {
    final size = 8 + payload.length;
    final out = BytesBuilder();
    out.add(_u32(size));
    out.add(ascii.encode(type));
    out.add(payload);
    return out.toBytes();
  }
}
