import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

/// Entry point of the standalone admin app. It talks to the same API and store
/// as the partner app, but only exposes the platform sign-in and /admin.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MarketplaceApp(adminOnly: true)));
}
