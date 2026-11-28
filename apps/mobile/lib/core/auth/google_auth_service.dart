import 'package:google_sign_in/google_sign_in.dart';

/// Raises [GoogleAuthService] failures with a stable code the UI can branch on.
class GoogleAuthException implements Exception {
  GoogleAuthException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'GoogleAuthException($code): $message';
}

/// Sign in with Google.
///
/// The OAuth client id is a public identifier passed at build time:
///   flutter build apk --dart-define=GOOGLE_CLIENT_ID=<web-client-id>.apps.googleusercontent.com
/// The *web* client id is used on both platforms: Android reads it as
/// `serverClientId` (that is what puts the Google email in the ID token), and
/// the web build uses it as `clientId`.
///
/// When no client id is compiled in, sign-in is simply not offered.
class GoogleAuthService {
  static const String clientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

  static bool get isConfigured => clientId.isNotEmpty;

  static bool _initialized = false;

  static Future<void> _ensureInitialized() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize(
      clientId: clientId,
      serverClientId: clientId,
    );
    _initialized = true;
  }

  /// Returns the Google ID token that the API verifies server-side.
  static Future<String> idToken() async {
    if (!isConfigured) {
      throw GoogleAuthException('NOT_CONFIGURED', 'Google sign-in is not configured in this build.');
    }
    await _ensureInitialized();

    final GoogleSignIn signIn = GoogleSignIn.instance;
    GoogleSignInAccount? account;

    if (signIn.supportsAuthenticate()) {
      // Android / iOS: our own button can open the native account chooser.
      account = await signIn.authenticate();
    } else {
      // Web: the Google SDK must own the button UI, so the best we can do from
      // a custom button is the browser's silent/one-tap prompt.
      account = await signIn.attemptLightweightAuthentication();
      if (account == null) {
        throw GoogleAuthException(
          'WEB_INTERACTIVE_REQUIRED',
          'The browser did not offer a Google account. Open the app on Android or allow third-party sign-in.',
        );
      }
    }

    final String? token = account.authentication.idToken;
    if (token == null || token.isEmpty) {
      throw GoogleAuthException('NO_ID_TOKEN', 'Google did not return an identity token.');
    }
    return token;
  }

  /// Clears the cached Google session (call on sign-out).
  static Future<void> signOut() async {
    if (!_initialized) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Signing out of the API must never fail because Google is unavailable.
    }
  }
}
