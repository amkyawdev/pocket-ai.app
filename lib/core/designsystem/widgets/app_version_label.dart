import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Renders `Pocket Studio v<version>` from the installed package so the shown
/// version can never drift from pubspec.yaml.
class AppVersionLabel extends StatelessWidget {
  const AppVersionLabel({super.key, this.style});

  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (context, snap) {
        final version = snap.data?.version;
        return Text(
          version == null ? 'Pocket Studio' : 'Pocket Studio v$version',
          style: style,
        );
      },
    );
  }
}