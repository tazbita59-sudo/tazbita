/// No-op replay client.
///
/// Session Replay runs on the browser build only (see `posthog_replay.js`), so
/// native platforms compile against these empty methods and behave exactly as
/// before.
abstract final class SessionReplay {
  /// Whether this build can record a browser session at all.
  static bool get isSupported => false;

  /// Returns `false`: nothing was initialized.
  static Future<bool> initialize({
    required String apiKey,
    required String apiHost,
    required bool consentGranted,
  }) async =>
      false;

  static Future<void> setConsent(bool granted) async {}

  static Future<void> identify({
    required String userId,
    required Map<String, Object?> properties,
  }) async {}

  static Future<void> capture(String event, [Map<String, Object?> properties = const {}]) async {}

  static Future<void> reset() async {}
}
