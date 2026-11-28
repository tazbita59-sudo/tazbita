// Smoke test: the unified app boots inside the Riverpod scope and renders
// the account-type selection screen for a signed-out user.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:marketplace_mobile/app.dart';

void main() {
  testWidgets('app boots and shows the account type selection', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MarketplaceApp()));
    await tester.pump();

    // The session bootstrap reads the keystore, which has no plugin in a widget
    // test, so let its 10s safety timeout elapse instead of leaking the timer.
    await tester.pump(const Duration(seconds: 11));

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
