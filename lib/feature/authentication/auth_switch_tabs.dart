import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:pocket_studio/core/designsystem/theme/colors.dart';

/// Register / Login navigation with a highlighted active tab.
class AuthSwitchTabs extends StatelessWidget {
  const AuthSwitchTabs({super.key, required this.selectedIndex});
  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < 2; i++)
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => context.go(i == 0 ? '/auth/register' : '/auth/login'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: i == selectedIndex
                          ? AppColors.violet.withValues(alpha: 0.16)
                          : Colors.transparent,
                      border: Border(
                        bottom: BorderSide(
                          width: 3,
                          color: i == selectedIndex ? AppColors.magenta : Colors.transparent,
                        ),
                      ),
                    ),
                    child: Text(
                      i == 0 ? 'Register' : 'Login',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: i == selectedIndex ? theme.colorScheme.onSurface : theme.colorScheme.onSurface.withValues(alpha: 0.65),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
