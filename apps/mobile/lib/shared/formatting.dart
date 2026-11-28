import 'package:intl/intl.dart';

/// Amounts arrive as integer minor units (piastres) — never floats.
///
/// Deliberately formats with `en_US` digits: Egyptian users read Western
/// numerals for prices, phones and dates even in Arabic (docs/10 §2).
String formatMoney(int amountMinor, {String currency = 'EGP'}) {
  final value = NumberFormat.decimalPattern('en_US').format(amountMinor / 100);
  return '$value $currency';
}

String formatCount(int value) => NumberFormat.decimalPattern('en_US').format(value);
