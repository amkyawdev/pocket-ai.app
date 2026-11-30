import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/app/router.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/designsystem/design/ps_design.dart';
import 'package:pocket_studio/core/designsystem/widgets/compact_action_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/glow_card.dart';
import 'package:pocket_studio/core/designsystem/widgets/ps_button.dart';
import 'package:pocket_studio/feature/images/image_edit_settings.dart';

/// Image import + editing: pick an image, apply real colour filters /
/// brightness / contrast / saturation / rotation, preview live, and save the
/// edited result as a PNG into the app's media folder.
class ImageEditorScreen extends ConsumerStatefulWidget {
  const ImageEditorScreen({super.key});

  @override
  ConsumerState<ImageEditorScreen> createState() => _ImageEditorScreenState();
}

class _ImageEditorScreenState extends ConsumerState<ImageEditorScreen> {
  final GlobalKey _previewKey = GlobalKey();
  File? _file;
  ImageEditSettings _settings = const ImageEditSettings();
  bool _saving = false;
  String? _savedPath;

  Future<void> _pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'],
      allowMultiple: false,
    );
    final path = result?.files.single.path;
    if (path == null || !mounted) return;
    setState(() {
      _file = File(path);
      _savedPath = null;
      _settings = const ImageEditSettings();
    });
  }

  Future<void> _save() async {
    final file = _file;
    if (file == null || _saving) return;
    setState(() => _saving = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _previewKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('Preview not ready.');
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('Could not encode PNG.');
      final dir = await ref.read(locationsProvider).media();
      final imagesDir = Directory('${dir.path}/images');
      if (!await imagesDir.exists()) await imagesDir.create(recursive: true);
      final out = File(
        '${imagesDir.path}/edited_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await out.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _savedPath = out.path;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved image: ${out.path}')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save image: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final file = _file;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => context.go(GoRoutes.dashboard),
            ),
            Expanded(
              child: Text(
                'Image Editor',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const Icon(Icons.image_outlined, color: AppColors.violetBright),
          ],
        ),
        const SizedBox(height: 12),
        if (file == null)
          PsGlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Icon(Icons.add_photo_alternate_outlined, size: 34),
                const SizedBox(height: 10),
                Text(
                  'Import an image to edit',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                PsButton.primary(
                  label: 'Choose image',
                  icon: Icons.folder_open_rounded,
                  expand: false,
                  onPressed: _pick,
                ),
              ],
            ),
          )
        else ...[
          GlowCard(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                SizedBox(
                  height: 320,
                  width: double.infinity,
                  child: RepaintBoundary(
                    key: _previewKey,
                    child: ColoredBox(
                      color: Colors.black,
                      child: Center(
                        child: ColorFiltered(
                          colorFilter: ColorFilter.matrix(
                            _settings.colorMatrix(),
                          ),
                          child: RotatedBox(
                            quarterTurns: _settings.rotationQuarterTurns,
                            child: Image.file(
                              file,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in ImageEditSettings.filters)
                      ChoiceChip(
                        label: Text(ImageEditSettings.filterLabels[f] ?? f),
                        selected: _settings.filter == f,
                        onSelected: (_) => setState(
                          () => _settings = _settings.copyWith(filter: f),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PsGlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _slider(
                  'Brightness',
                  _settings.brightness,
                  -1,
                  1,
                  (v) => setState(
                    () => _settings = _settings.copyWith(brightness: v),
                  ),
                ),
                _slider(
                  'Contrast',
                  _settings.contrast,
                  0.5,
                  2,
                  (v) => setState(
                    () => _settings = _settings.copyWith(contrast: v),
                  ),
                ),
                _slider(
                  'Saturation',
                  _settings.saturation,
                  0,
                  2,
                  (v) => setState(
                    () => _settings = _settings.copyWith(saturation: v),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: CompactActionButton(
                        icon: Icons.rotate_90_degrees_cw_rounded,
                        label: 'Rotate 90°',
                        onPressed: () =>
                            setState(() => _settings = _settings.rotate()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CompactActionButton(
                        icon: Icons.restart_alt_rounded,
                        label: 'Reset',
                        onPressed: () => setState(
                          () => _settings = const ImageEditSettings(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PsGlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PsButton.primary(
                  label: _saving ? 'Saving…' : 'Save edited PNG',
                  icon: Icons.save_alt_rounded,
                  onPressed: _saving ? null : _save,
                ),
                const SizedBox(height: 8),
                CompactActionButton(
                  icon: Icons.folder_open_rounded,
                  label: 'Choose another image',
                  onPressed: _saving ? null : _pick,
                ),
                if (_savedPath != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        size: 16,
                        color: AppColors.aqua,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _savedPath!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.electricBlueBright,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return Row(
      children: [
        SizedBox(
          width: 84,
          child: Text(label, style: const TextStyle(fontSize: 12.5)),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            value.toStringAsFixed(2),
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 11.5),
          ),
        ),
      ],
    );
  }
}