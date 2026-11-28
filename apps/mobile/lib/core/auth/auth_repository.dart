import '../network/api_client.dart';
import '../storage/token_store.dart';
import 'google_auth_service.dart';
import 'models.dart';

class AuthRepository {
  AuthRepository(this._api, this._store);

  final ApiClient _api;
  final TokenStore _store;

  Future<SessionPayload> login({
    required String identifier,
    required String password,
    required AccountType accountType,
  }) async {
    final json = await _api.post('/auth/login', body: {
      'identifier': identifier,
      'password': password,
      'accountTypeHint': accountType.name.toUpperCase(),
    });
    await _store.save(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
    );
    return SessionPayload.fromJson(json['session'] as Map<String, dynamic>);
  }

  /// Self-serve signup. The API activates the account immediately and returns a
  /// session, so the caller is signed in without an OTP round trip.
  Future<SessionPayload> registerFreelancer({
    required String fullName,
    required String phone,
    required String password,
    required String cityId,
    String? email,
  }) async {
    final json = await _api.post('/auth/freelancer/register', body: {
      'fullName': fullName,
      'phone': phone,
      'password': password,
      'confirmPassword': password,
      'cityId': cityId,
      'acceptedTerms': true,
      if (email != null && email.isNotEmpty) 'email': email,
    });
    await _store.save(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
    );
    return SessionPayload.fromJson(json['session'] as Map<String, dynamic>);
  }

  /// Exchanges a Google ID token for an API session. The server verifies the
  /// token and creates or links the account to its Google email.
  Future<SessionPayload> signInWithGoogle({required String idToken}) async {
    final json = await _api.post('/auth/google', body: {'idToken': idToken});
    await _store.save(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
    );
    return SessionPayload.fromJson(json['session'] as Map<String, dynamic>);
  }

  Future<SessionPayload> verifyOtp({required String verificationId, required String code}) async {
    final json = await _api.post('/auth/register/verify-otp', body: {
      'verificationId': verificationId,
      'code': code,
    });
    await _store.save(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
    );
    return SessionPayload.fromJson(json['session'] as Map<String, dynamic>);
  }

  Future<ActivationPreview> activationVerify(String token) async {
    final json = await _api.post('/auth/activation/verify', body: {'token': token});
    return ActivationPreview.fromJson(json);
  }

  Future<SessionPayload> activationSetPassword({
    required String activationSessionId,
    required String password,
  }) async {
    final json = await _api.post('/auth/activation/set-password', body: {
      'activationSessionId': activationSessionId,
      'password': password,
    });
    await _store.save(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
    );
    return SessionPayload.fromJson(json['session'] as Map<String, dynamic>);
  }

  /// Cold start: rotate the stored refresh token, then load the session.
  /// Any failure is a signed-out state, not an error screen.
  Future<SessionPayload?> restore() async {
    final refreshToken = await _store.refreshToken;
    if (refreshToken == null) return null;

    try {
      final rotated = await _api.post('/auth/refresh', body: {'refreshToken': refreshToken});
      final accessToken = rotated['accessToken'] as String;
      await _store.save(
        accessToken: accessToken,
        refreshToken: rotated['refreshToken'] as String,
      );
      final session = await _api.get('/auth/session', token: accessToken);
      return SessionPayload.fromJson(session);
    } on ApiException {
      await _store.clear();
      return null;
    }
  }

  Future<void> logout() async {
    final token = await _store.accessToken;
    try {
      if (token != null) await _api.post('/auth/logout', token: token);
    } on ApiException {
      // Local sign-out must succeed even when the network does not.
    } finally {
      await _store.clear();
      await GoogleAuthService.signOut();
    }
  }

  Future<String?> accessToken() => _store.accessToken;
}
