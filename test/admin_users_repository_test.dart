import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_studio/feature/settings/data/admin_users_repository.dart';

void main() {
  group('AdminUser.fromJson', () {
    test('parses a full approved user row', () {
      final user = AdminUser.fromJson({
        'email': 'a@example.com',
        'name': 'Alice',
        'status': 'approved',
        'verified': 1,
        'created_at': '2026-11-28T10:00:00.000Z',
        'approved_at': '2026-11-28T11:00:00.000Z',
      });
      expect(user.email, 'a@example.com');
      expect(user.name, 'Alice');
      expect(user.status, 'approved');
      expect(user.verified, isTrue);
      expect(user.isActive, isTrue);
      expect(user.createdAt, isNotNull);
      expect(user.approvedAt, isNotNull);
    });

    test('missing fields fall back to safe defaults', () {
      final user = AdminUser.fromJson(const {});
      expect(user.email, '');
      expect(user.name, '');
      expect(user.status, 'pending');
      expect(user.verified, isFalse);
      expect(user.isActive, isFalse);
      expect(user.createdAt, isNull);
      expect(user.approvedAt, isNull);
    });

    test('only approved rows count as active', () {
      expect(
        AdminUser.fromJson({'status': 'pending'}).isActive,
        isFalse,
      );
      expect(
        AdminUser.fromJson({'status': 'rejected'}).isActive,
        isFalse,
      );
      expect(
        AdminUser.fromJson({'status': 'approved', 'verified': 0}).isActive,
        isTrue,
      );
    });
  });
}