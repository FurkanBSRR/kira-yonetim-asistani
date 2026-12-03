/// Kira zam hesaplaması sırasında geçersiz giriş verildiğinde fırlatılan hata.
///
/// [message] doğrudan kullanıcıya gösterilebilecek doğal Türkçe metin içerir.
class RentIncreaseException implements Exception {
  const RentIncreaseException(this.message);

  final String message;

  @override
  String toString() => 'RentIncreaseException: $message';
}

/// Kira zam hesaplamasının sonucu.
class RentIncreaseResult {
  const RentIncreaseResult({
    required this.currentMonthlyRent,
    required this.cpiAverageRate,
    required this.appliedIncreaseRate,
    required this.legalMaxMonthlyRent,
    required this.newMonthlyRent,
    required this.increaseAmount,
    required this.newYearlyRent,
    required this.exceedsLegalLimit,
    this.desiredIncreaseRate,
    this.nextIncreaseDate,
  });

  /// Mevcut aylık kira bedeli (₺).
  final double currentMonthlyRent;

  /// TÜFE 12 aylık ortalaması (%).
  final double cpiAverageRate;

  /// Kullanıcının girdiği isteğe bağlı artış oranı (%).
  final double? desiredIncreaseRate;

  /// Hesaplamada fiilen uygulanan artış oranı (%).
  ///
  /// [desiredIncreaseRate] verilmemişse veya [cpiAverageRate] değerini
  /// aşıyorsa [cpiAverageRate] uygulanır; aksi halde [desiredIncreaseRate]
  /// uygulanır.
  final double appliedIncreaseRate;

  /// Yasal üst sınıra göre ulaşılabilecek en yüksek yeni aylık kira (₺).
  final double legalMaxMonthlyRent;

  /// Hesaplanan yeni aylık kira bedeli (₺).
  final double newMonthlyRent;

  /// Aylık kira artış tutarı (₺).
  final double increaseAmount;

  /// Hesaplanan yeni yıllık kira bedeli (₺).
  final double newYearlyRent;

  /// İstenen artış oranının TÜFE 12 aylık ortalamasını aşıp aşmadığı.
  final bool exceedsLegalLimit;

  /// Sözleşme başlangıç tarihi verilmişse bir sonraki kira artış tarihi.
  final DateTime? nextIncreaseDate;
}

/// Türk Borçlar Kanunu m. 344 kapsamında konut kirası zam hesaplayıcısı.
///
/// Saf Dart ile yazılmıştır; Flutter bağımlılığı yoktur.
class RentIncreaseCalculator {
  RentIncreaseCalculator._();

  /// Kabul edilen en yüksek oran (%).
  static const double maxRatePercent = 1000;

  /// Kira artışını hesaplar.
  ///
  /// - [currentMonthlyRent] 0'dan büyük olmalıdır.
  /// - [cpiAverageRate] ve verildiyse [desiredIncreaseRate] 0–1000 aralığında
  ///   olmalıdır.
  /// - [desiredIncreaseRate], [cpiAverageRate] değerini aşarsa sonuç yasal
  ///   üst sınırla sınırlandırılır ve [RentIncreaseResult.exceedsLegalLimit]
  ///   `true` döner.
  static RentIncreaseResult calculate({
    required double currentMonthlyRent,
    required double cpiAverageRate,
    double? desiredIncreaseRate,
    DateTime? contractStartDate,
    DateTime? referenceDate,
  }) {
    if (currentMonthlyRent.isNaN ||
        currentMonthlyRent.isInfinite ||
        currentMonthlyRent <= 0) {
      throw const RentIncreaseException(
        "Mevcut aylık kira 0'dan büyük olmalıdır.",
      );
    }

    if (cpiAverageRate.isNaN ||
        cpiAverageRate.isInfinite ||
        cpiAverageRate < 0 ||
        cpiAverageRate > maxRatePercent) {
      throw const RentIncreaseException(
        'TÜFE 12 aylık ortalaması %0 ile %1000 arasında olmalıdır.',
      );
    }

    if (desiredIncreaseRate != null &&
        (desiredIncreaseRate.isNaN ||
            desiredIncreaseRate.isInfinite ||
            desiredIncreaseRate < 0 ||
            desiredIncreaseRate > maxRatePercent)) {
      throw const RentIncreaseException(
        'İstenen artış oranı %0 ile %1000 arasında olmalıdır.',
      );
    }

    final bool exceedsLegalLimit =
        desiredIncreaseRate != null && desiredIncreaseRate > cpiAverageRate;

    final double appliedIncreaseRate = desiredIncreaseRate == null
        ? cpiAverageRate
        : (exceedsLegalLimit ? cpiAverageRate : desiredIncreaseRate);

    final double legalMaxMonthlyRent =
        currentMonthlyRent * (1 + cpiAverageRate / 100);
    final double newMonthlyRent =
        currentMonthlyRent * (1 + appliedIncreaseRate / 100);
    final double increaseAmount = newMonthlyRent - currentMonthlyRent;
    final double newYearlyRent = newMonthlyRent * 12;

    final DateTime? upcomingIncreaseDate = contractStartDate == null
        ? null
        : nextIncreaseDate(contractStartDate, referenceDate: referenceDate);

    return RentIncreaseResult(
      currentMonthlyRent: currentMonthlyRent,
      cpiAverageRate: cpiAverageRate,
      desiredIncreaseRate: desiredIncreaseRate,
      appliedIncreaseRate: appliedIncreaseRate,
      legalMaxMonthlyRent: legalMaxMonthlyRent,
      newMonthlyRent: newMonthlyRent,
      increaseAmount: increaseAmount,
      newYearlyRent: newYearlyRent,
      exceedsLegalLimit: exceedsLegalLimit,
      nextIncreaseDate: upcomingIncreaseDate,
    );
  }

  /// Sözleşme başlangıç tarihine göre bir sonraki kira artış tarihini
  /// (yıl dönümünü) döndürür.
  ///
  /// Kira artışı yılda bir kez yapılabildiğinden ilk artış tarihi başlangıçtan
  /// en az 1 yıl sonrasıdır. [referenceDate] verilmezse bugünün tarihi esas
  /// alınır. Artık yıllarda (29 Şubat) Şubat ayının son günü korunur.
  static DateTime nextIncreaseDate(
    DateTime contractStartDate, {
    DateTime? referenceDate,
  }) {
    final DateTime start = DateTime(
      contractStartDate.year,
      contractStartDate.month,
      contractStartDate.day,
    );
    final DateTime now = referenceDate ?? DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);

    int year = start.year + 1;
    DateTime candidate = _anniversaryInYear(start, year);
    while (candidate.isBefore(today)) {
      year++;
      candidate = _anniversaryInYear(start, year);
    }
    return candidate;
  }

  static DateTime _anniversaryInYear(DateTime start, int year) {
    final int lastDayOfMonth = DateTime(year, start.month + 1, 0).day;
    final int clampedDay = start.day > lastDayOfMonth
        ? lastDayOfMonth
        : start.day;
    return DateTime(year, start.month, clampedDay);
  }
}
