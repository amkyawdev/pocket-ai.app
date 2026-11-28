import 'package:flutter/material.dart';

import '../../app/theme/colors.dart';

/// Primary / secondary / ghost buttons with the studio look.
class PsButton extends StatelessWidget {
  const PsButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : _style = 0;

  const PsButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : _style = 1;

  const PsButton.ghost({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : _style = 2;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool expand;
  final int _style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    final enabled = onPressed != null && !loading;

    Widget body = switch (_style) {
      0 => FilledButton(
        onPressed: enabled ? onPressed : null,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 50),
          backgroundColor: AppColors.electricBlue,
          foregroundColor: Colors.white,
          disabledBackgroundColor: theme.disabledColor.withValues(alpha: 0.3),
          shape: shape,
          elevation: 0,
        ),
        child: _content(theme, lightText: true),
      ),
      1 => OutlinedButton(
        onPressed: enabled ? onPressed : null,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 50),
          foregroundColor: theme.colorScheme.onSurface,
          side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.8)),
          shape: shape,
        ),
        child: _content(theme),
      ),
      _ => TextButton(
        onPressed: enabled ? onPressed : null,
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: AppColors.electricBlueBright,
          shape: shape,
        ),
        child: _content(theme),
      ),
    };

    if (!expand) return SizedBox(width: 150, child: body);
    return body;
  }

  Widget _content(ThemeData theme, {bool lightText = false}) {
    final labelWidget = Text(
      label,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: lightText ? Colors.white : null,
      ),
    );
    if (loading) {
      return SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2.4,
          color: lightText ? Colors.white : theme.colorScheme.primary,
        ),
      );
    }
    if (icon == null) return labelWidget;
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [Icon(icon, size: 19), const SizedBox(width: 8), labelWidget],
    );
  }
}
