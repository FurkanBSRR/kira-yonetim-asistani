import 'package:flutter_test/flutter_test.dart';
import 'package:rental_contract_app/features/calculator/domain/rent_increase.dart';

void main() {
  group('RentIncreaseCalculator.calculate - temel hesaplama', () {
    test('TÜFE 12 aylık ortalamasına göre yeni kira, artış ve yıllık kira hesaplar', () {
      final RentIncreaseResult result = RentIncreaseCalculator.calculate(
        currentMonthlyRent: 20000,
        cpiAverageRate: 50,
      );

      expect(result.currentMonthlyRent, 20000);
      expect(result.cpiAverageRate, 50);
      expect(result.desiredIncreaseRate, isNull);
      expect(result.appliedIncreaseRate, 50);
      expect(result.legalMaxMonthlyRent, 30000);
      expect(result.newMonthlyRent, 30000);
      expect(result.increaseAmount, 10000);
      expect(result.newYearlyRent, 360000);
      expect(result.exceedsLegalLimit, isFalse);
      expect(result.nextIncreaseDate, isNull);
    });

    test('ondalıklı TÜFE oranını doğru hesaplar', () {
      final RentIncreaseResult result = RentIncreaseCalculator.calculate(
        currentMonthlyRent: 20000,
        cpiAverageRate: 58.51,
      );

      expect(result.newMonthlyRent, closeTo(31702, 0.001));
      expect(result.increaseAmount, closeTo(11702, 0.001));
      expect(result.newYearlyRent, closeTo(380424, 0.001));
      expect(result.exceedsLegalLimit, isFalse);
    });

    test('0 ve 1000 sınır oranlarını geçerli kabul eder', () {
      final RentIncreaseResult zeroRate = RentIncreaseCalculator.calculate(
        currentMonthlyRent: 15000,
        cpiAverageRate: 0,
      );
      expect(zeroRate.newMonthlyRent, 15000);
      expect(zeroRate.increaseAmount, 0);
      expect(zeroRate.newYearlyRent, 180000);

      final RentIncreaseResult maxRate = RentIncreaseCalculator.calculate(
        currentMonthlyRent: 1000,
        cpiAverageRate: 1000,
      );
      expect(maxRate.newMonthlyRent, 11000);
      expect(maxRate.increaseAmount, 10000);
      expect(maxRate.newYearlyRent, 132000);
    });
  });

  group(
    'RentIncreaseCalculator.calculate - istenen artış oranı sınırlaması',
    () {
      test(
        'istenen oran TÜFE ortalamasının altındaysa istenen oranı uygular',
        () {
          final RentIncreaseResult result = RentIncreaseCalculator.calculate(
            currentMonthlyRent: 20000,
            cpiAverageRate: 50,
            desiredIncreaseRate: 30,
          );

          expect(result.exceedsLegalLimit, isFalse);
          expect(result.appliedIncreaseRate, 30);
          expect(result.legalMaxMonthlyRent, 30000);
          expect(result.newMonthlyRent, 26000);
          expect(result.increaseAmount, 6000);
          expect(result.newYearlyRent, 312000);
        },
      );

      test('istenen oran TÜFE ortalamasına eşitse sınır aşımı sayılmaz', () {
        final RentIncreaseResult result = RentIncreaseCalculator.calculate(
          currentMonthlyRent: 20000,
          cpiAverageRate: 45,
          desiredIncreaseRate: 45,
        );

        expect(result.exceedsLegalLimit, isFalse);
        expect(result.appliedIncreaseRate, 45);
        expect(result.newMonthlyRent, 29000);
      });

      test(
        'istenen oran TÜFE ortalamasını aşarsa yasal sınırla sınırlandırır',
        () {
          final RentIncreaseResult result = RentIncreaseCalculator.calculate(
            currentMonthlyRent: 20000,
            cpiAverageRate: 50,
            desiredIncreaseRate: 75,
          );

          expect(result.exceedsLegalLimit, isTrue);
          expect(result.desiredIncreaseRate, 75);
          expect(result.appliedIncreaseRate, 50);
          expect(result.legalMaxMonthlyRent, 30000);
          expect(result.newMonthlyRent, 30000);
          expect(result.increaseAmount, 10000);
          expect(result.newYearlyRent, 360000);
        },
      );
    },
  );

  group('RentIncreaseCalculator.nextIncreaseDate - yıl dönümü hesabı', () {
    test(
      'ilk yıl dolmadan sözleşme başlangıcının 1. yıl dönümünü döndürür',
      () {
        final DateTime nextDate = RentIncreaseCalculator.nextIncreaseDate(
          DateTime(2026, 5, 15, 14, 30),
          referenceDate: DateTime(2026, 12, 3, 9, 0),
        );

        expect(nextDate, DateTime(2027, 5, 15));
      },
    );

    test('birden fazla yıl geçmişse gelecekteki ilk yıl dönümünü döndürür', () {
      final DateTime nextDate = RentIncreaseCalculator.nextIncreaseDate(
        DateTime(2023, 4, 10),
        referenceDate: DateTime(2026, 12, 3),
      );

      expect(nextDate, DateTime(2027, 4, 10));
    });

    test('referans tarih tam yıl dönümü ise o günü döndürür', () {
      final DateTime nextDate = RentIncreaseCalculator.nextIncreaseDate(
        DateTime(2025, 12, 3),
        referenceDate: DateTime(2026, 12, 3),
      );

      expect(nextDate, DateTime(2026, 12, 3));
    });

    test(
      'ileri tarihli sözleşmede ilk artış tarihi başlangıçtan 1 yıl sonradır',
      () {
        final DateTime nextDate = RentIncreaseCalculator.nextIncreaseDate(
          DateTime(2027, 2, 1),
          referenceDate: DateTime(2026, 12, 3),
        );

        expect(nextDate, DateTime(2028, 2, 1));
      },
    );

    test(
      'artık yıl 29 Şubat başlangıcını artık olmayan yılda 28 Şubat yapar',
      () {
        final DateTime nonLeapYear = RentIncreaseCalculator.nextIncreaseDate(
          DateTime(2024, 2, 29),
          referenceDate: DateTime(2024, 6, 1),
        );
        expect(nonLeapYear, DateTime(2025, 2, 28));

        final DateTime nextLeapYear = RentIncreaseCalculator.nextIncreaseDate(
          DateTime(2024, 2, 29),
          referenceDate: DateTime(2027, 6, 1),
        );
        expect(nextLeapYear, DateTime(2028, 2, 29));
      },
    );

    test('calculate içinde contractStartDate verilirse sonucu doldurur', () {
      final RentIncreaseResult result = RentIncreaseCalculator.calculate(
        currentMonthlyRent: 25000,
        cpiAverageRate: 40,
        contractStartDate: DateTime(2026, 3, 1),
        referenceDate: DateTime(2026, 12, 3),
      );

      expect(result.nextIncreaseDate, DateTime(2027, 3, 1));
    });
  });

  group('RentIncreaseCalculator.calculate - geçersiz giriş hataları', () {
    test('kira 0 veya negatif olduğunda Türkçe mesajlı exception fırlatır', () {
      expect(
        () => RentIncreaseCalculator.calculate(
          currentMonthlyRent: 0,
          cpiAverageRate: 50,
        ),
        throwsA(
          isA<RentIncreaseException>().having(
            (e) => e.message,
            'message',
            contains('kira'),
          ),
        ),
      );

      expect(
        () => RentIncreaseCalculator.calculate(
          currentMonthlyRent: -5000,
          cpiAverageRate: 50,
        ),
        throwsA(isA<RentIncreaseException>()),
      );
    });

    test(
      'TÜFE oranı negatif veya 1000 üzerinde olduğunda exception fırlatır',
      () {
        expect(
          () => RentIncreaseCalculator.calculate(
            currentMonthlyRent: 20000,
            cpiAverageRate: -1,
          ),
          throwsA(
            isA<RentIncreaseException>().having(
              (e) => e.message,
              'message',
              contains('TÜFE'),
            ),
          ),
        );

        expect(
          () => RentIncreaseCalculator.calculate(
            currentMonthlyRent: 20000,
            cpiAverageRate: 1000.01,
          ),
          throwsA(isA<RentIncreaseException>()),
        );
      },
    );

    test(
      'istenen oran negatif veya 1000 üzerinde olduğunda exception fırlatır',
      () {
        expect(
          () => RentIncreaseCalculator.calculate(
            currentMonthlyRent: 20000,
            cpiAverageRate: 50,
            desiredIncreaseRate: -0.5,
          ),
          throwsA(
            isA<RentIncreaseException>().having(
              (e) => e.message,
              'message',
              contains('İstenen artış oranı'),
            ),
          ),
        );

        expect(
          () => RentIncreaseCalculator.calculate(
            currentMonthlyRent: 20000,
            cpiAverageRate: 50,
            desiredIncreaseRate: 1200,
          ),
          throwsA(isA<RentIncreaseException>()),
        );
      },
    );
  });
}
