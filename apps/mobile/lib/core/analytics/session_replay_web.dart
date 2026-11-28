import 'dart:js_interop';

/// Browser implementation of the PostHog Session Replay client.
///
/// The posthog-js instance lives in `web/posthog_replay.js`; this file only
/// speaks to the small bridge it installs on `window.marketplaceSessionReplay`,
/// so no SDK state is duplicated in Dart.
extension type _ReplayBridge._(JSObject _) implements JSObject {
  external void initialize(JSAny config);
  external void setConsent(bool granted);
  external void identify(String userId, JSAny properties);
  external void capture(String event, JSAny properties);
  external void reset();
}

@JS('marketplaceSessionReplay')
external JSAny? get _bridgeGlobal;

abstract final class SessionReplay {
  /// The module script loads alongside Flutter's bootstrap, so wait for it
  /// instead of losing the first events of a session.
  static const _waitAttempts = 40;
  static const _waitStep = Duration(milliseconds: 100);

  static bool get isSupported => _bridge != null;

  static _ReplayBridge? get _bridge {
    final value = _bridgeGlobal;
    if (value == null || value.isUndefinedOrNull) return null;
    return _ReplayBridge._(value as JSObject);
  }

  static Future<_ReplayBridge?> _ready() async {
    for (var attempt = 0; attempt < _waitAttempts; attempt++) {
      final bridge = _bridge;
      if (bridge != null) return bridge;
      await Future<void>.delayed(_waitStep);
    }
    return null;
  }

  /// Returns `false` when the web build has no project token or the bridge did
  /// not load; analytics then stays silent instead of breaking the app.
  static Future<bool> initialize({
    required String apiKey,
    required String apiHost,
    required bool consentGranted,
  }) async {
    if (apiKey.isEmpty) return false;
    final bridge = await _ready();
    if (bridge == null) return false;
    bridge.initialize({
      'apiKey': apiKey,
      'apiHost': apiHost,
      'consent': consentGranted,
    }.jsify()!);
    return true;
  }

  static Future<void> setConsent(bool granted) async {
    _bridge?.setConsent(granted);
  }

  /// Never pass a name, a phone number or a CV URL here: the replay is linked to
  /// the account id only.
  static Future<void> identify({
    required String userId,
    required Map<String, Object?> properties,
  }) async {
    _bridge?.identify(userId, properties.jsify()!);
  }

  static Future<void> capture(String event, [Map<String, Object?> properties = const {}]) async {
    _bridge?.capture(event, properties.jsify()!);
  }

  static Future<void> reset() async {
    _bridge?.reset();
  }
}
