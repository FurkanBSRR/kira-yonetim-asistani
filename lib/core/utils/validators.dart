import 'formatters.dart';

/// Form alanları için ortak doğrulayıcılar.
///
/// Her doğrulayıcı `TextFormField.validator` ile uyumludur: geçerli girişte
/// `null`, geçersiz girişte kullanıcıya gösterilecek Türkçe hata mesajı döner.
class Validators {
  Validators._();

  /// Firebase Authentication'ın kabul ettiği en kısa şifre uzunluğu.
  static const int minPasswordLength = 6;

  static final RegExp _emailRegExp = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}$',
  );
  static final RegExp _digitsOnly = RegExp(r'^\d+$');

  // ---------------------------------------------------------------------------
  // Ad Soyad
  // ---------------------------------------------------------------------------

  static String? fullName(String? value) {
    final String text = value?.trim() ?? '';
    if (text.isEmpty) return 'Ad soyad alanı zorunludur.';
    if (text.split(RegExp(r'\s+')).length < 2) {
      return 'Lütfen adınızı ve soyadınızı birlikte girin.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // E-posta
  // ---------------------------------------------------------------------------

  static String? email(String? value) {
    final String text = value?.trim() ?? '';
    if (text.isEmpty) return 'E-posta adresi zorunludur.';
    if (!_emailRegExp.hasMatch(text)) {
      return 'Geçerli bir e-posta adresi girin (ör. ornek@mail.com).';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // TC Kimlik No
  // ---------------------------------------------------------------------------

  /// TC kimlik numarasını resmi kontrol algoritmasıyla doğrular:
  /// - 11 haneli olmalı ve ilk hane 0 olamaz.
  /// - 10. hane: ((1, 3, 5, 7, 9. hanelerin toplamı × 7) − (2, 4, 6, 8.
  ///   hanelerin toplamı)) mod 10.
  /// - 11. hane: ilk 10 hanenin toplamı mod 10.
  static bool isValidTcNo(String tcNo) {
    if (!RegExp(r'^[1-9]\d{10}$').hasMatch(tcNo)) return false;

    final List<int> d = tcNo.split('').map(int.parse).toList();
    final int oddSum = d[0] + d[2] + d[4] + d[6] + d[8];
    final int evenSum = d[1] + d[3] + d[5] + d[7];

    final int tenthDigit = (oddSum * 7 - evenSum) % 10;
    if (d[9] != tenthDigit) return false;

    final int eleventhDigit = d.take(10).reduce((a, b) => a + b) % 10;
    return d[10] == eleventhDigit;
  }

  static String? tcNo(String? value) {
    final String text = value?.trim() ?? '';
    if (text.isEmpty) return 'TC kimlik numarası zorunludur.';
    if (!_digitsOnly.hasMatch(text)) {
      return 'TC kimlik numarası yalnızca rakamlardan oluşmalıdır.';
    }
    if (text.length != 11) return 'TC kimlik numarası 11 haneli olmalıdır.';
    if (text.startsWith('0')) return 'TC kimlik numarası 0 ile başlayamaz.';
    if (!isValidTcNo(text)) {
      return 'Geçersiz TC kimlik numarası. Lütfen kontrol edin.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Telefon
  // ---------------------------------------------------------------------------

  /// Türk cep telefonu numarasını `+90 5XX XXX XX XX` biçimine çevirir.
  ///
  /// Kabul edilen girişler: `05321112233`, `5321112233`, `+905321112233`,
  /// `905321112233` (boşluk, tire ve parantez serbesttir).
  /// Geçersiz numarada `null` döner.
  static String? normalizePhone(String? value) {
    if (value == null) return null;

    String digits = value.replaceAll(RegExp(r'[\s\-()]'), '');
    if (digits.startsWith('+')) digits = digits.substring(1);
    if (!_digitsOnly.hasMatch(digits)) return null;

    if (digits.length == 12 && digits.startsWith('90')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }

    if (!RegExp(r'^5\d{9}$').hasMatch(digits)) return null;

    return '+90 ${digits.substring(0, 3)} ${digits.substring(3, 6)} '
        '${digits.substring(6, 8)} ${digits.substring(8)}';
  }

  static String? phone(String? value) {
    final String text = value?.trim() ?? '';
    if (text.isEmpty) return 'Telefon numarası zorunludur.';
    if (normalizePhone(text) == null) {
      return 'Geçerli bir cep telefonu numarası girin (ör. 0532 123 45 67).';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Şifre
  // ---------------------------------------------------------------------------

  static String? password(String? value) {
    final String text = value ?? '';
    if (text.isEmpty) return 'Şifre zorunludur.';
    if (text.length < minPasswordLength) {
      return 'Şifre en az $minPasswordLength karakter olmalıdır.';
    }
    return null;
  }

  static String? confirmPassword(String? value, String originalPassword) {
    final String text = value ?? '';
    if (text.isEmpty) return 'Lütfen şifrenizi tekrar girin.';
    if (text != originalPassword) return 'Şifreler eşleşmiyor.';
    return null;
  }

  // ---------------------------------------------------------------------------
  // Mülk adresi
  // ---------------------------------------------------------------------------

  static String? address(String? value) {
    final String text = value?.trim() ?? '';
    if (text.isEmpty) return 'Mülk adresi zorunludur.';
    if (text.length < 10) {
      return 'Lütfen mahalle, sokak, kapı no ve ilçe/il içeren açık adres girin.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Tutarlar (kira / depozito)
  // ---------------------------------------------------------------------------

  /// Türk Borçlar Kanunu md. 342: depozito en fazla 3 aylık kira olabilir.
  static const int maxDepositMonths = 3;

  static const String depositLimitMessage =
      "Türk Borçlar Kanunu'na göre depozito en fazla 3 aylık kira bedeli "
      'olabilir.';

  /// Zorunlu ve sıfırdan büyük tutar. [fieldName] mesajda kullanılır
  /// (ör. "Aylık kira").
  static String? amount(String? value, {required String fieldName}) {
    final double? parsed = Formatters.parseAmount(value);
    if (parsed == null) return '$fieldName zorunludur.';
    if (parsed <= 0) return "$fieldName 0'dan büyük olmalıdır.";
    return null;
  }

  /// Depozito zorunludur, 0 olabilir, ancak 3 aylık kirayı aşamaz.
  static String? deposit(String? value, {required double? monthlyRent}) {
    final double? parsed = Formatters.parseAmount(value);
    if (parsed == null) return 'Depozito zorunludur. Depozito yoksa 0 yazın.';
    if (isDepositOverLimit(deposit: parsed, monthlyRent: monthlyRent)) {
      return depositLimitMessage;
    }
    return null;
  }

  static bool isDepositOverLimit({
    required double deposit,
    required double? monthlyRent,
  }) {
    if (monthlyRent == null) return false;
    return deposit > monthlyRent * maxDepositMonths;
  }

  // ---------------------------------------------------------------------------
  // IBAN
  // ---------------------------------------------------------------------------

  /// Boşlukları kaldırır ve büyük harfe çevirir.
  static String normalizeIban(String value) =>
      value.replaceAll(RegExp(r'\s'), '').toUpperCase();

  /// Türk IBAN'ını doğrular: `TR` + 24 rakam (toplam 26 karakter) ve
  /// ISO 13616 mod-97 kontrolü (ilk 4 karakter sona alınır, harfler sayıya
  /// çevrilir (A=10 … Z=35), sonucun 97'ye bölümünden kalan 1 olmalıdır).
  static bool isValidIban(String value) {
    final String iban = normalizeIban(value);
    if (!RegExp(r'^TR\d{24}$').hasMatch(iban)) return false;

    final String rearranged = iban.substring(4) + iban.substring(0, 4);
    int remainder = 0;
    for (final int code in rearranged.codeUnits) {
      // Rakamlar olduğu gibi, harfler 10–35 olarak eklenir.
      final String part = code >= 65
          ? (code - 55).toString()
          : String.fromCharCode(code);
      for (final int digit in part.codeUnits) {
        remainder = (remainder * 10 + (digit - 48)) % 97;
      }
    }
    return remainder == 1;
  }

  static String? iban(String? value) {
    final String iban = normalizeIban(value ?? '');
    if (iban.isEmpty) return 'IBAN zorunludur.';
    if (!iban.startsWith('TR')) return 'IBAN TR ile başlamalıdır.';
    if (iban.length != 26) {
      return 'IBAN 26 karakter olmalıdır (TR + 24 rakam).';
    }
    if (!RegExp(r'^TR\d{24}$').hasMatch(iban)) {
      return "IBAN'da TR'den sonra yalnızca rakam bulunmalıdır.";
    }
    if (!isValidIban(iban)) {
      return 'Geçersiz IBAN. Lütfen numarayı kontrol edin.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Ödeme günü
  // ---------------------------------------------------------------------------

  static String? paymentDay(String? value) {
    final String text = value?.trim() ?? '';
    if (text.isEmpty) return 'Ödeme günü zorunludur.';
    final int? day = int.tryParse(text);
    if (day == null || day < 1 || day > 28) {
      return 'Ödeme günü 1 ile 28 arasında olmalıdır.';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Tarihler
  // ---------------------------------------------------------------------------

  static String? startDate(DateTime? start) {
    if (start == null) return 'Lütfen başlangıç tarihini seçin.';
    return null;
  }

  static String? endDate(DateTime? start, DateTime? end) {
    if (end == null) return 'Lütfen bitiş tarihini seçin.';
    if (start != null && !end.isAfter(start)) {
      return 'Bitiş tarihi başlangıç tarihinden sonra olmalıdır.';
    }
    return null;
  }
}
