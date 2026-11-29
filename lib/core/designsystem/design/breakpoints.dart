import 'package:flutter/widgets.dart';

/// Responsive breakpoints (Design.md): compact < 600, medium 600–1024,
/// expanded > 1024.
enum PsBreakpoint { compact, medium, expanded }

abstract class Breakpoints {
  static const double mediumMin = 600;
  static const double expandedMin = 1024;

  /// Max readable content width for wide/tablet layouts.
  static const double maxContentWidth = 720;

  static PsBreakpoint fromWidth(double width) {
    if (width < mediumMin) return PsBreakpoint.compact;
    if (width < expandedMin) return PsBreakpoint.medium;
    return PsBreakpoint.expanded;
  }

  static PsBreakpoint of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);

  static bool isCompact(BuildContext context) =>
      of(context) == PsBreakpoint.compact;
}
