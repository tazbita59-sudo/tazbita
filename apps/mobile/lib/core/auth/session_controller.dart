import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';
import '../storage/token_store.dart';
import 'auth_repository.dart';
import 'google_auth_service.dart';
import 'models.dart';

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());
final tokenStoreProvider = Provider<TokenStore>((ref) => TokenStore());

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);

enum SessionStatus { booting, unauthenticated, authenticated }

class SessionState {
  const SessionState({
    this.status = SessionStatus.booting,
    this.session,
    this.error,
  });

  final SessionStatus status;
  final SessionPayload? session;
  final String? error;

  bool get isAuthenticated => status == SessionStatus.authenticated && session != null;
  bool get isBooting => status == SessionStatus.booting;
  AccountType? get accountType => session?.user.accountType;

  SessionState copyWith({SessionStatus? status, SessionPayload? session, String? error}) => SessionState(
        status: status ?? this.status,
        session: session ?? this.session,
        error: error,
      );
}

class SessionController extends StateNotifier<SessionState> {
  SessionController(this._repository) : super(const SessionState()) {
    _bootstrap();
  }

  final AuthRepository _repository;

  /// Must always leave [SessionStatus.booting]: the router parks the app on the
  /// splash screen while booting, so any uncaught error here would hang the app
  /// there forever instead of showing the login screen.
  Future<void> _bootstrap() async {
    try {
      final session = await _repository.restore().timeout(const Duration(seconds: 10));
      state = session == null
          ? const SessionState(status: SessionStatus.unauthenticated)
          : SessionState(status: SessionStatus.authenticated, session: session);
    } catch (_) {
      state = const SessionState(status: SessionStatus.unauthenticated);
    }
  }

  Future<void> login({
    required String identifier,
    required String password,
    required AccountType accountType,
  }) async {
    final session = await _repository.login(
      identifier: identifier,
      password: password,
      accountType: accountType,
    );
    state = SessionState(status: SessionStatus.authenticated, session: session);
  }

  /// Signup returns a live session: the account is created as ACTIVE in the
  /// API and the router moves the user home as soon as the state flips.
  Future<void> registerFreelancer({
    required String fullName,
    required String phone,
    required String password,
    String? email,
  }) async {
    final session = await _repository.registerFreelancer(
      fullName: fullName,
      phone: phone,
      password: password,
      cityId: 'cty_tanta',
      email: email,
    );
    state = SessionState(status: SessionStatus.authenticated, session: session);
  }

  /// Google sign-in / sign-up: the account is linked to the Google email.
  Future<void> signInWithGoogle() async {
    final idToken = await GoogleAuthService.idToken();
    final session = await _repository.signInWithGoogle(idToken: idToken);
    state = SessionState(status: SessionStatus.authenticated, session: session);
  }

  Future<void> verifyOtp({required String verificationId, required String code}) async {
    final session = await _repository.verifyOtp(verificationId: verificationId, code: code);
    state = SessionState(status: SessionStatus.authenticated, session: session);
  }

  Future<ActivationPreview> verifyActivationToken(String token) =>
      _repository.activationVerify(token);

  Future<void> completeActivation({required String activationSessionId, required String password}) async {
    final session = await _repository.activationSetPassword(
      activationSessionId: activationSessionId,
      password: password,
    );
    state = SessionState(status: SessionStatus.authenticated, session: session);
  }

  Future<void> refreshSession() async {
    // A failed refresh must not knock out a working session: keep the current
    // state and let the caller stay on screen.
    try {
      final session = await _repository.restore().timeout(const Duration(seconds: 10));
      if (session == null) {
        state = const SessionState(status: SessionStatus.unauthenticated);
        return;
      }
      state = SessionState(status: SessionStatus.authenticated, session: session);
    } catch (_) {
      // Keep whatever session we already have.
    }
  }

  Future<void> logout() async {
    await _repository.logout();
    state = const SessionState(status: SessionStatus.unauthenticated);
  }
}

final sessionControllerProvider = StateNotifierProvider<SessionController, SessionState>(
  (ref) => SessionController(ref.watch(authRepositoryProvider)),
);
