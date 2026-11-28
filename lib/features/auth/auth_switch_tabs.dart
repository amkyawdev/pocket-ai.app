import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Register / Login segmented switch used at the top of both auth screens
/// (sample design).
class AuthSwitchTabs extends StatelessWidget {
  const AuthSwitchTabs({super.key, required this.selectedIndex});
  final int selectedIndex; // 0 = Register, 1 = Login

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<int>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: 0, label: Text('Register')),
        ButtonSegment(value: 1, label: Text('Login')),
      ],
      selected: {selectedIndex},
      onSelectionChanged: (s) {
        if (s.first == 0) {
          context.go('/auth/register');
        } else {
          context.go('/auth/login');
        }
      },
    );
  }
}
