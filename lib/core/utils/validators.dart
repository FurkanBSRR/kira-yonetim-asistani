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
}
