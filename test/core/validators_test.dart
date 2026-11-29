import 'package:flutter_test/flutter_test.dart';
import 'package:rental_contract_app/core/utils/validators.dart';

void main() {
  group('TC Kimlik No', () {
    test('geçerli numaraları kabul eder', () {
      for (final tc in ['12345678950', '23456789138', '56789123416']) {
        expect(Validators.isValidTcNo(tc), isTrue, reason: tc);
        expect(Validators.tcNo(tc), isNull, reason: tc);
      }
    });

    test('kontrol hanesi yanlış olanı reddeder', () {
      expect(Validators.isValidTcNo('12345678951'), isFalse); // 11. hane
      expect(Validators.isValidTcNo('12345678940'), isFalse); // 10. hane
      expect(
        Validators.tcNo('12345678951'),
        'Geçersiz TC kimlik numarası. Lütfen kontrol edin.',
      );
    });

    test('biçim hatalarına uygun mesaj verir', () {
      expect(Validators.tcNo(''), 'TC kimlik numarası zorunludur.');
      expect(
        Validators.tcNo('1234567895'),
        'TC kimlik numarası 11 haneli olmalıdır.',
      );
      expect(
        Validators.tcNo('02345678950'),
        'TC kimlik numarası 0 ile başlayamaz.',
      );
      expect(
        Validators.tcNo('12345a78950'),
        'TC kimlik numarası yalnızca rakamlardan oluşmalıdır.',
      );
    });
  });

  group('E-posta', () {
    test('geçerli adresleri kabul eder', () {
      expect(Validators.email('ahmet.yilmaz@example.com'), isNull);
      expect(Validators.email('  test+kira@mail.com.tr '), isNull);
    });

    test('geçersiz adresleri reddeder', () {
      expect(Validators.email(''), 'E-posta adresi zorunludur.');
      for (final email in ['ahmet', 'ahmet@', 'ahmet@mail', '@mail.com']) {
        expect(Validators.email(email), isNotNull, reason: email);
      }
    });
  });

  group('Telefon', () {
    test('farklı yazımları tek biçime çevirir', () {
      const expected = '+90 532 111 22 33';
      for (final input in [
        '05321112233',
        '5321112233',
        '+905321112233',
        '905321112233',
        '0532 111 22 33',
        '+90 532 111 22 33',
      ]) {
        expect(Validators.normalizePhone(input), expected, reason: input);
        expect(Validators.phone(input), isNull, reason: input);
      }
    });

    test('geçersiz numaraları reddeder', () {
      expect(Validators.phone(''), 'Telefon numarası zorunludur.');
      for (final input in ['02161112233', '532111', '053211122334', 'abc']) {
        expect(Validators.normalizePhone(input), isNull, reason: input);
        expect(Validators.phone(input), isNotNull, reason: input);
      }
    });
  });

  group('Şifre', () {
    test('en az 6 karakter ister', () {
      expect(Validators.password(''), 'Şifre zorunludur.');
      expect(Validators.password('12345'), 'Şifre en az 6 karakter olmalıdır.');
      expect(Validators.password('123456'), isNull);
    });

    test('şifre tekrarı eşleşmeli', () {
      expect(
        Validators.confirmPassword('abcdef', 'abcdeg'),
        'Şifreler eşleşmiyor.',
      );
      expect(Validators.confirmPassword('abcdef', 'abcdef'), isNull);
    });
  });

  group('Ad Soyad', () {
    test('ad ve soyadı birlikte ister', () {
      expect(Validators.fullName(''), 'Ad soyad alanı zorunludur.');
      expect(
        Validators.fullName('Ahmet'),
        'Lütfen adınızı ve soyadınızı birlikte girin.',
      );
      expect(Validators.fullName('Ahmet Yılmaz'), isNull);
    });
  });

  group('IBAN', () {
    test('geçerli IBAN\'ları kabul eder (boşluklu/küçük harfli dahil)', () {
      for (final iban in [
        'TR180006200119000006672315',
        'TR440001000201000012345678',
        'TR18 0006 2001 1900 0006 6723 15',
        'tr290006400000112345678901',
      ]) {
        expect(Validators.iban(iban), isNull, reason: iban);
      }
    });

    test('hatalı IBAN\'lara uygun mesaj verir', () {
      expect(Validators.iban(''), 'IBAN zorunludur.');
      expect(
        Validators.iban('DE89370400440532013000'),
        'IBAN TR ile başlamalıdır.',
      );
      expect(
        Validators.iban('TR1800062001190000066723'),
        'IBAN 26 karakter olmalıdır (TR + 24 rakam).',
      );
      expect(
        Validators.iban('TR18000620011900000667231A'),
        "IBAN'da TR'den sonra yalnızca rakam bulunmalıdır.",
      );
      // Son hane değiştirildi → mod-97 kontrolü başarısız.
      expect(
        Validators.iban('TR180006200119000006672316'),
        'Geçersiz IBAN. Lütfen numarayı kontrol edin.',
      );
    });
  });

  group('Tutar ve depozito', () {
    test('aylık kira zorunlu ve sıfırdan büyük olmalı', () {
      expect(
        Validators.amount('', fieldName: 'Aylık kira'),
        'Aylık kira zorunludur.',
      );
      expect(
        Validators.amount('0', fieldName: 'Aylık kira'),
        "Aylık kira 0'dan büyük olmalıdır.",
      );
      expect(Validators.amount('25.000', fieldName: 'Aylık kira'), isNull);
    });

    test('depozito 3 aylık kirayı aşamaz', () {
      expect(Validators.deposit('30.000', monthlyRent: 10000), isNull);
      expect(Validators.deposit('0', monthlyRent: 10000), isNull);
      expect(
        Validators.deposit('30.001', monthlyRent: 10000),
        Validators.depositLimitMessage,
      );
      expect(
        Validators.depositLimitMessage,
        "Türk Borçlar Kanunu'na göre depozito en fazla 3 aylık kira bedeli "
        'olabilir.',
      );
    });
  });

  group('Ödeme günü ve tarihler', () {
    test('ödeme günü 1–28 arasında olmalı', () {
      for (final day in ['1', '15', '28']) {
        expect(Validators.paymentDay(day), isNull, reason: day);
      }
      for (final day in ['0', '29', '31', 'a']) {
        expect(
          Validators.paymentDay(day),
          'Ödeme günü 1 ile 28 arasında olmalıdır.',
          reason: day,
        );
      }
      expect(Validators.paymentDay(''), 'Ödeme günü zorunludur.');
    });

    test('bitiş tarihi başlangıçtan sonra olmalı', () {
      final start = DateTime(2026, 3, 1);
      expect(Validators.endDate(start, DateTime(2027, 3, 1)), isNull);
      expect(
        Validators.endDate(start, start),
        'Bitiş tarihi başlangıç tarihinden sonra olmalıdır.',
      );
      expect(
        Validators.endDate(start, DateTime(2026, 2, 1)),
        'Bitiş tarihi başlangıç tarihinden sonra olmalıdır.',
      );
      expect(Validators.endDate(start, null), 'Lütfen bitiş tarihini seçin.');
    });
  });
}
