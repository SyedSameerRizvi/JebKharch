import 'package:supabase_flutter/supabase_flutter.dart';

// Public by design: row-level security protects the data. Never put a
// secret or service_role key here.
const _url = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://rszndlsrlsknhgpzdqez.supabase.co',
);
const _key = String.fromEnvironment(
  'SUPABASE_KEY',
  defaultValue: 'sb_publishable_EQkTjNX5mvC9arwfhYRVMw_pb6AT5Uh',
);

/// Another phone changed the backup between our check and our upload.
class BackupChanged implements Exception {}

/// Sign-up with an email that already has a verified account.
class AccountExists implements Exception {}

/// Supabase login and the one encrypted backup per user (AGENTS.md 7.4).
/// Methods throw on failure; `secret` is the derived login value, never the
/// password the user typed.
class Cloud {
  Cloud(this._client);

  /// Null when the build has no Supabase config: account UI is then hidden.
  static Future<Cloud?> connect() async {
    if (_url.isEmpty || _key.isEmpty) return null;
    final s = await Supabase.initialize(
      url: _url,
      publishableKey: _key,
      // Users type emailed codes, so no links and no PKCE.
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.implicit,
        detectSessionInUri: false,
      ),
    );
    return Cloud(s.client);
  }

  final SupabaseClient _client;
  GoTrueClient get _auth => _client.auth;

  static const _limit = Duration(seconds: 20);

  String? get email => _auth.currentUser?.email;

  Future<void> signUp(String email, String secret) async {
    final res = await _auth
        .signUp(email: email, password: secret)
        .timeout(_limit);
    // Supabase hides an existing account by returning a user with no identity.
    if (res.session == null && (res.user?.identities ?? []).isEmpty) {
      throw AccountExists();
    }
  }

  Future<void> resendSignUpCode(String email) =>
      _auth.resend(type: OtpType.signup, email: email).timeout(_limit);

  Future<void> sendResetCode(String email) =>
      _auth.resetPasswordForEmail(email).timeout(_limit);

  /// A correct code logs the user in.
  Future<void> verifyCode(String email, String code, {required bool reset}) =>
      _auth
          .verifyOTP(
            email: email,
            token: code,
            type: reset ? OtpType.recovery : OtpType.signup,
          )
          .timeout(_limit);

  Future<void> setSecret(String secret) async {
    try {
      await _auth.updateUser(UserAttributes(password: secret)).timeout(_limit);
    } on AuthException catch (e) {
      if (e.code != 'same_password') rethrow;
    }
  }

  Future<void> logIn(String email, String secret) =>
      _auth.signInWithPassword(email: email, password: secret).timeout(_limit);

  Future<void> logOutOtherPhones() =>
      _auth.signOut(scope: SignOutScope.others).timeout(_limit);

  Future<void> logOut() => _auth.signOut().timeout(_limit);

  Future<DateTime?> backupTime() async {
    final row = await _client
        .from('backups')
        .select('updated_at')
        .maybeSingle()
        .timeout(_limit);
    return row == null ? null : _time(row);
  }

  /// `recovery` is the backup key locked with the recovery code.
  Future<({String payload, String? recovery, DateTime time})?>
  download() async {
    final row = await _client
        .from('backups')
        .select('payload, recovery, updated_at')
        .maybeSingle()
        .timeout(_limit);
    return row == null
        ? null
        : (
            payload: row['payload'] as String,
            recovery: row['recovery'] as String?,
            time: _time(row),
          );
  }

  /// Replaces only the backup made at [expected] (null = there is none yet), so
  /// two phones cannot overwrite each other unseen. Without [recovery] the
  /// stored one is kept.
  Future<DateTime> upload(
    String payload, {
    required DateTime? expected,
    String? recovery,
  }) async {
    final table = _client.from('backups');
    final row = {'payload': payload, 'recovery': ?recovery};
    try {
      final saved =
          await (expected == null
                  ? table.insert({'user_id': _auth.currentUser!.id, ...row})
                  : table
                        .update(row)
                        .eq('user_id', _auth.currentUser!.id)
                        .eq('updated_at', expected.toIso8601String()))
              .select('updated_at')
              .timeout(_limit);
      if (saved.isEmpty) throw BackupChanged();
      return _time(saved.first);
    } on PostgrestException catch (e) {
      if (e.code == '23505') throw BackupChanged(); // someone inserted first
      rethrow;
    }
  }

  Future<void> deleteAccount() =>
      _client.rpc<void>('delete_account').timeout(_limit);

  static DateTime _time(Map<String, dynamic> row) =>
      DateTime.parse(row['updated_at'] as String).toUtc();
}
