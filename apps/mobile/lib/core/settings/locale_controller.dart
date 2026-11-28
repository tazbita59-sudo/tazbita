import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/session_controller.dart';

/// Arabic is the default; English is a full translation (docs/10 §6).
class LocaleController extends StateNotifier<Locale> {
  LocaleController(this._ref) : super(const Locale('ar')) {
    _restore();
  }

  final Ref _ref;

  Future<void> _restore() async {
    final saved = await _ref.read(tokenStoreProvider).readLocale();
    if (saved != null && (saved == 'ar' || saved == 'en')) {
      state = Locale(saved);
    }
  }

  Future<void> setLanguage(String code) async {
    state = Locale(code);
    await _ref.read(tokenStoreProvider).saveLocale(code);
  }
}

final localeProvider = StateNotifierProvider<LocaleController, Locale>(
  (ref) => LocaleController(ref),
);
