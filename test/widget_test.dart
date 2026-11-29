import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pocket_studio/core/common/utils/validators.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('email validation basics', () {
    expect(Validators.email('me@example.com').isValid, isTrue);
    expect(Validators.email('nope').isValid, isFalse);
    expect(Validators.email('').isValid, isFalse);
  });

  test('password validation basics', () {
    expect(Validators.password('short').isValid, isFalse);
    expect(Validators.password('longenough1').isValid, isTrue);
  });
}
