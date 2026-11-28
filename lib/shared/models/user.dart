/// A locally-known user profile.
///
/// In the default build there is no remote backend, so accounts live on-device
/// behind the [AuthRepository] abstraction. A real backend (see README) can
/// replace `LocalDemoAuthRepository` with a remote implementation that returns
/// the same shape.
class PsUser {
  const PsUser({
    required this.id,
    required this.email,
    this.displayName,
    required this.emailVerified,
    required this.createdAt,
    required this.authProvider,
  });

  final String id;
  final String email;
  final String? displayName;
  final bool emailVerified;
  final DateTime createdAt;

  /// e.g. `local_email_demo`, `google`, `firebase`, `supabase`.
  final String authProvider;

  bool get isDemo => authProvider == 'local_email_demo';

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'displayName': displayName,
    'emailVerified': emailVerified,
    'createdAt': createdAt.toIso8601String(),
    'authProvider': authProvider,
  };

  static PsUser fromJson(Map<String, dynamic> json) => PsUser(
    id: json['id'] as String,
    email: json['email'] as String,
    displayName: json['displayName'] as String?,
    emailVerified: json['emailVerified'] as bool? ?? false,
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    authProvider: json['authProvider'] as String? ?? 'local_email_demo',
  );

  PsUser copyWith({String? displayName, bool? emailVerified}) => PsUser(
    id: id,
    email: email,
    displayName: displayName ?? this.displayName,
    emailVerified: emailVerified ?? this.emailVerified,
    createdAt: createdAt,
    authProvider: authProvider,
  );
}
