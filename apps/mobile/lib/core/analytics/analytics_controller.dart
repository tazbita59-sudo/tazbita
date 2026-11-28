import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session_controller.dart';
import '../storage/token_store.dart';
import 'session_replay.dart';

/// Journey events reuse the names in docs/01 §7, so a PostHog funnel lines up
/// with the server-side `analytics_events` rows.
abstract final class JourneyEvent {
  static const signedIn = 'signed_in';
  static const signedOut = 'signed_out';
  static const jobViewed = 'job_viewed';
  static const searchPerformed = 'search_performed';
  static const applicationSubmitted = 'application_submitted';
}

/// Session Replay with the user's consent kept on the device.
///
/// Consent defaults to off: nothing is recorded until it is granted from the
/// profile screen, and revoking it stops recording immediately (docs/11 R14).
/// The project token arrives as a build-time define, never from this file.
class AnalyticsController extends StateNotifier<bool> {
  AnalyticsController(this._store) : super(false) {
    _restore();
  }

  final TokenStore _store;

  static const apiKey = String.fromEnvironment('POSTHOG_API_KEY');
  static const apiHost = String.fromEnvironment(
    'POSTHOG_API_HOST',
    defaultValue: 'https://us.i.posthog.com',
  );

  /// False until `flutter run --dart-define=POSTHOG_API_KEY=phc_...` is used.
  bool get isConfigured => apiKey.isNotEmpty;

  bool get isRecording => state;

  Future<void> _restore() async {
    final granted = await _store.readAnalyticsConsent() ?? false;
    state = granted;
    if (!isConfigured) return;
    await SessionReplay.initialize(
      apiKey: apiKey,
      apiHost: apiHost,
      consentGranted: granted,
    );
  }

  Future<void> setConsent(bool granted) async {
    state = granted;
    await _store.saveAnalyticsConsent(granted);
    await SessionReplay.setConsent(granted);
  }

  /// Links a replay to the signed-in account by id and role only — never the
  /// name, phone number or any document.
  void trackSessionChange(SessionState? previous, SessionState current) {
    final wasAuthenticated = previous?.isAuthenticated ?? false;
    final user = current.session?.user;

    if (current.isAuthenticated && user != null) {
      SessionReplay.identify(
        userId: user.id,
        properties: {
          'account_type': user.accountType.name,
          'locale': user.locale,
          'business_verified': current.session?.business?.isVerified ?? false,
        },
      );
      if (!wasAuthenticated) {
        capture(JourneyEvent.signedIn, {'account_type': user.accountType.name});
      }
    } else if (wasAuthenticated) {
      capture(JourneyEvent.signedOut, const {});
      SessionReplay.reset();
    }
  }

  /// Recorded to the session timeline only when the user has consented; the
  /// SDK drops everything else.
  void capture(String event, [Map<String, Object?> properties = const {}]) {
    if (!isConfigured) return;
    SessionReplay.capture(event, properties);
  }
}

final analyticsProvider = StateNotifierProvider<AnalyticsController, bool>((ref) {
  final controller = AnalyticsController(ref.watch(tokenStoreProvider));
  ref.listen<SessionState>(
    sessionControllerProvider,
    controller.trackSessionChange,
    fireImmediately: true,
  );
  return controller;
});
