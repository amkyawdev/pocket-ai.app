import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/core/designsystem/theme/theme.dart';
import 'package:pocket_studio/feature/authentication/data/auth_repository.dart';
import 'package:pocket_studio/feature/onboarding/get_started_screen.dart';
import 'package:pocket_studio/feature/authentication/login_screen.dart';
import 'package:pocket_studio/feature/authentication/register_screen.dart';
import 'package:pocket_studio/feature/home/dashboard_screen.dart';
import 'package:pocket_studio/feature/settings/settings_screen.dart';
import 'package:pocket_studio/core/model/user.dart';

/// Auth repo that never touches secure storage / network.
class _FakeAuth implements AuthRepository {
  @override
  Future<PsUser?> currentUser() async => null;
  @override
  Future<PsUser> register({
    required String email,
    required String password,
    String? displayName,
  }) async => throw UnimplementedError();
  @override
  Future<PsUser> login({required String email, required String password}) async =>
      throw UnimplementedError();
  @override
  Future<void> logout() async {}
  @override
  Future<void> sendPasswordReset({required String email}) async {}
  @override
  Future<PsUser> markEmailVerified(PsUser user) async => user;
  @override
  Future<void> deleteAccount(PsUser user) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sizes = <String, Size>{
    'small 360x640': const Size(360, 640),
    'phone 411x891': const Size(411, 891),
    'tablet 800x1280': const Size(800, 1280),
  };
  final scales = <double>[1.0, 1.5];

  final screens = <String, Widget Function()>{
    'GetStarted': () => const GetStartedScreen(),
    'Login': () => const LoginScreen(),
    'Register': () => const RegisterScreen(),
    'Settings': () => const SettingsScreen(),
    'Dashboard': () => const DashboardScreen(),
  };

  for (final entry in screens.entries) {
    for (final s in sizes.entries) {
      for (final portrait in const [true, false]) {
        for (final scale in scales) {
          final size = portrait
              ? s.value
              : Size(s.value.height, s.value.width);
          testWidgets(
            '${entry.key} no overflow @ ${s.key} '
            '${portrait ? "portrait" : "landscape"} scale $scale',
            (tester) async {
              SharedPreferences.setMockInitialValues({});
              final prefs = await SharedPreferences.getInstance();
              tester.view.physicalSize = size;
              tester.view.devicePixelRatio = 1.0;
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);

              await tester.pumpWidget(
                ProviderScope(
                  overrides: [
                    prefsProvider.overrideWithValue(prefs),
                    authRepositoryProvider.overrideWithValue(_FakeAuth()),
                    dashboardRecentProvider.overrideWith(
                      (ref) async => <DashboardRecentItem>[],
                    ),
                  ],
                  child: MaterialApp(
                    theme: buildPsTheme(dark: true),
                    home: Scaffold(
                      body: MediaQuery(
                        data: MediaQueryData(
                          size: size,
                          textScaler: TextScaler.linear(scale),
                        ),
                        child: entry.value(),
                      ),
                    ),
                  ),
                ),
              );
              await tester.pump();
              // Only fail on genuine layout overflow (RenderFlex / RenderBox).
              final ex = tester.takeException();
              if (ex is FlutterError &&
                  ex.message.toLowerCase().contains('overflowed')) {
                fail('Layout overflow: ${ex.message}');
              }
            },
          );
        }
      }
    }
  }
}
