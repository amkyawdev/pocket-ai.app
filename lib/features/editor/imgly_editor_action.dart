import 'package:flutter/foundation.dart';
import 'package:imgly_editor/imgly_editor.dart';

/// Launches the IMG.LY CE.SDK video editor — a real editing surface with
/// motion, effects, filters, text and export. Evaluation mode (watermark on
/// export) unless a license is passed: --dart-define=CESDK_LICENSE=<key>.
const String _cesdkLicense = String.fromEnvironment('CESDK_LICENSE');

Future<String?> openImglyEditor() async {
  final settings = EditorSettings(
    license: _cesdkLicense.isEmpty ? null : _cesdkLicense,
    userId: 'pocket_studio',
  );
  final result = await IMGLYEditor.openEditor(
    preset: EditorPreset.video,
    settings: settings,
  );
  final artifact = result?.artifact;
  debugPrint('IMG.LY editor result: $artifact');
  return artifact;
}
