// PostHog Session Replay for the Flutter web build.
//
// Flutter has no JavaScript bundler, so the SDK is not resolved from
// node_modules at runtime: index.html maps the bare specifier `posthog-js`
// (import map) to the build of the version pinned in the repository's
// package.json. Keep the two in step when upgrading.
//
// Dart drives this bridge through lib/core/analytics/session_replay_web.dart.

import posthog from 'posthog-js';

// Calls that arrive before initialize() finishes (session restore is async on
// the Dart side) wait here instead of being dropped.
const pending = [];

const sessionReplay = {
  ready: false,

  /**
   * Starts the client and turns recording on only when `consent` is true.
   * Consent is owned by the app (docs/11 R14); the browser's Do Not Track
   * signal is honoured as well.
   */
  initialize(config) {
    const apiKey = config && config.apiKey;
    if (!apiKey || sessionReplay.ready) {
      return;
    }
    posthog.init(apiKey, {
      api_host: (config && config.apiHost) || 'https://us.i.posthog.com',
      defaults: '2025-05-24',
      // Nothing leaves the browser until the app opts the user in below.
      opt_out_capturing_by_default: true,
      respect_dnt: true,
      disable_session_recording: true,
      // The interface is a canvas: DOM autocapture and pageviews see nothing
      // useful, so journeys are reported explicitly from Dart.
      autocapture: false,
      capture_pageview: false,
      capture_pageleave: false,
      disable_surveys: true,
      session_recording: {
        // Phone numbers, CV uploads and cover notes are typed here.
        maskAllInputs: true,
        maskTextSelector: '*',
        blockSelector: '.ph-no-capture',
        // Flutter paints to a canvas; recording its pixels would store the
        // masked-but-legible text of every screen.
        recordCanvas: false,
      },
    });
    sessionReplay.ready = true;
    sessionReplay.setConsent(Boolean(config && config.consent));

    while (pending.length > 0) {
      const call = pending.shift();
      sessionReplay[call[0]].apply(sessionReplay, call.slice(1));
    }
  },

  setConsent(granted) {
    if (!sessionReplay.ready) {
      pending.push(['setConsent', granted]);
      return;
    }
    if (granted) {
      posthog.opt_in_capturing({ capture_event_name: false });
      posthog.startSessionRecording();
    } else {
      posthog.stopSessionRecording();
      posthog.opt_out_capturing();
    }
  },

  identify(userId, properties) {
    if (!sessionReplay.ready) {
      pending.push(['identify', userId, properties]);
      return;
    }
    if (!userId) {
      return;
    }
    posthog.identify(userId, properties || {});
  },

  capture(event, properties) {
    if (!sessionReplay.ready) {
      pending.push(['capture', event, properties]);
      return;
    }
    posthog.capture(event, properties || {});
  },

  reset() {
    if (!sessionReplay.ready) {
      pending.push(['reset']);
      return;
    }
    posthog.reset();
  },
};

window.marketplaceSessionReplay = sessionReplay;
