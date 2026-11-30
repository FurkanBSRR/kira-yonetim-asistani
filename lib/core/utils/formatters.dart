import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Ekranda gösterim için ortak biçimlendiriciler.
class Formatters {
  Formatters._();

  static final NumberFormat _grouped = NumberFormat.decimalPattern('tr_TR');

  /// `25000` → `25.000 ₺`
  static String currency(num amount) => '${_grouped.format(amount)} ₺';

  /// `25000` → `25.000` (form alanlarına başlangıç değeri yazmak için).
  static String amountInput(num amount) => _grouped.format(amount);

  /// `25.000`, `25000`, `25.000 ₺` → `25000.0`. Boş veya geçersizse `null`.
  static double? parseAmount(String? text) {
    if (text == null) return null;
    final String digits = text.replaceAll(RegExp(r'[.\s₺]'), '');
    if (digits.isEmpty) return null;
    return double.tryParse(digits);
  }

  /// `DateTime(2026, 3, 1)` → `01.03.2026`
  ///
  /// Yerel ayar verisi gerektirmemesi için elle biçimlendirilir.
  static String date(DateTime date) {
    final String day = date.day.toString().padLeft(2, '0');
    final String month = date.month.toString().padLeft(2, '0');
    return '$day.$month.${date.year}';
  }

  /// `DateTime(2026, 11, 29, 18, 5)` → `29.11.2026 18:05`
  static String dateTime(DateTime value) {
    final String hour = value.hour.toString().padLeft(2, '0');
    final String minute = value.minute.toString().padLeft(2, '0');
    return '${date(value)} $hour:$minute';
  }

  /// Eksik bilgi için ekranda gösterilen işaret.
  static const String missing = '—';

  /// Boş veya `null` metin için [missing] döndürür.
  static String orMissing(String? value) {
    final String? trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? missing : trimmed;
  }

  /// TC kimlik no'yu son 4 hanesi hariç maskeler:
  /// `12345678950` → `*******8950`. Boşsa [missing].
  static String maskTcNo(String? tcNo) {
    final String digits = (tcNo ?? '').replaceAll(RegExp(r'\s'), '');
    if (digits.isEmpty) return missing;
    if (digits.length <= 4) return '*' * digits.length;
    return '${'*' * (digits.length - 4)}${digits.substring(digits.length - 4)}';
  }

  /// `TR180006200119000006672315` → `TR18 0006 2001 1900 0006 6723 15`
  static String iban(String iban) {
    final String clean = iban.replaceAll(' ', '').toUpperCase();
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < clean.length; i++) {
      if (i > 0 && i % 4 == 0) buffer.write(' ');
      buffer.write(clean[i]);
    }
    return buffer.toString();
  }

  /// İki tarih arasındaki tam ay sayısı (sözleşme süresini göstermek için).
  static int monthsBetween(DateTime start, DateTime end) {
    int months = (end.year - start.year) * 12 + end.month - start.month;
    if (end.day < start.day) months--;
    return months;
  }
}

/// Tutar alanında yazarken binlik ayırıcı ekler: `25000` → `25.000`.
/// Yalnızca tam lira girişine izin verir (en fazla 9 hane).
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    String digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 9) digits = digits.substring(0, 9);
    digits = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (digits.isEmpty) return const TextEditingValue();

    final String formatted = Formatters.amountInput(int.parse(digits));
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// IBAN alanını büyük harfe çevirir ve dörtlü gruplar halinde gösterir.
class IbanInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    String clean = newValue.text.toUpperCase().replaceAll(
      RegExp(r'[^A-Z0-9]'),
      '',
    );
    if (clean.length > 26) clean = clean.substring(0, 26);

    final String formatted = Formatters.iban(clean);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
