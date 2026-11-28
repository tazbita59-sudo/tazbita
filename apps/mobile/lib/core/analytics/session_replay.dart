// PostHog Session Replay, browser only.
//
// Web builds talk to the posthog-js bridge in `web/posthog_replay.js`; every
// other platform gets the no-op in `session_replay_stub.dart`, so the Android
// build keeps its current behaviour.
export 'session_replay_stub.dart' if (dart.library.js_interop) 'session_replay_web.dart';
