import 'package:cloud_firestore/cloud_firestore.dart';

import '../../contracts/domain/contract.dart';

/// Bir dekontun kapsayabileceği en fazla ay sayısı (peşin ödeme). Güvenlik
/// kuralları dekontun kapsadığı her ayı tek tek doğruladığı için sınırlıdır.
const int maxMonthsPerReceipt = 6;

/// Ayın durumu.
///
/// `unpaid` → (kiracı dekont yükler) `pending` → (ev sahibi) `paid`,
/// eksik geldiyse `short` (kiracı kalanı tamamlar → yine `pending`) veya
/// reddedilirse yeniden `unpaid`.
enum PaymentStatus {
  unpaid('unpaid', 'Ödenmedi'),
  pending('pending', 'Onay Bekliyor'),
  short('short', 'Eksik Ödeme'),
  paid('paid', 'Ödendi');

  const PaymentStatus(this.value, this.label);

  final String value;
  final String label;

  static PaymentStatus fromValue(String value) => values.firstWhere(
    (e) => e.value == value,
    orElse: () => throw ArgumentError('Unknown payment status: $value'),
  );
}

/// Dekontun durumu (ev sahibinin incelemesi).
enum ReceiptStatus {
  pending('pending', 'Onay Bekliyor'),
  confirmed('confirmed', 'Onaylandı'),
  short('short', 'Eksik Ödeme'),
  rejected('rejected', 'Reddedildi');

  const ReceiptStatus(this.value, this.label);

  final String value;
  final String label;

  static ReceiptStatus fromValue(String value) => values.firstWhere(
    (e) => e.value == value,
    orElse: () => throw ArgumentError('Unknown receipt status: $value'),
  );
}

/// `contracts/{contractId}/payments/{monthId}`: ayın özeti.
///
/// Belge, o ay için ilk işlem yapıldığında oluşur. Belgesi olmayan ay
/// "ödenmedi" sayılır; ayların listesi sözleşmeden hesaplanır
/// ([buildPaymentPeriods]).
class Payment {
  const Payment({
    required this.monthId,
    required this.dueDate,
    required this.amount,
    required this.status,
    this.receiptId,
    this.paidAt,
  });

  /// Belge kimliği: `yyyy-MM` (ör. `2026-12`).
  final String monthId;
  final DateTime dueDate;
  final double amount;
  final PaymentStatus status;

  /// Ayı kapsayan güncel dekont. Elden ödenip ev sahibince işaretlenen
  /// ayda boştur.
  final String? receiptId;
  final DateTime? paidAt;

  factory Payment.fromMap(String monthId, Map<String, dynamic> map) {
    return Payment(
      monthId: monthId,
      dueDate: parseFirestoreDate(map['dueDate'])!,
      amount: (map['amount'] as num).toDouble(),
      status: PaymentStatus.fromValue(map['status'] as String),
      receiptId: map['receiptId'] as String?,
      paidAt: parseFirestoreDate(map['paidAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'dueDate': dueDate,
      'amount': amount,
      'status': status.value,
      'receiptId': receiptId,
      'paidAt': paidAt,
    };
  }
}

/// `contracts/{contractId}/receipts/{receiptId}`: kiracının yüklediği dekont.
///
/// Tutar her zaman kira tutarının katıdır ([monthIds] kadar ay) — kısmi
/// ödeme yoktur. Tek istisna tamamlama dekontu ([topUpOf]): ev sahibi bir
/// dekontu "eksik ödeme" olarak işaretlediğinde kiracı tam olarak kalan
/// tutarı öder. Eksik ve tamamlama dekontları kayıtta birlikte kalır.
class Receipt {
  const Receipt({
    required this.id,
    required this.amount,
    required this.monthIds,
    required this.receiptUrl,
    required this.status,
    this.receivedAmount,
    this.remainingAmount,
    this.topUpOf,
    this.note,
    required this.uploadedAt,
    this.reviewedAt,
  });

  final String id;

  /// Kiracının ödediğini bildirdiği tutar.
  final double amount;

  /// Kapsadığı aylar (`yyyy-MM`), ardışık ve sıralı.
  final List<String> monthIds;

  /// Dekont: base64 `data:` adresi (JPEG, PNG veya PDF).
  final String receiptUrl;
  final ReceiptStatus status;

  /// Eksik ödemede ev sahibinin hesabına gerçekten gelen tutar ve kalan.
  final double? receivedAmount;
  final double? remainingAmount;

  /// Tamamlama dekontuysa, tamamladığı eksik dekontun kimliği.
  final String? topUpOf;

  /// Ev sahibinin notu: ret nedeni (zorunlu) veya eksik ödeme açıklaması.
  final String? note;
  final DateTime uploadedAt;
  final DateTime? reviewedAt;

  bool get isTopUp => topUpOf != null;

  factory Receipt.fromMap(String id, Map<String, dynamic> map) {
    return Receipt(
      id: id,
      amount: (map['amount'] as num).toDouble(),
      monthIds: List<String>.from(map['monthIds'] as List),
      receiptUrl: map['receiptUrl'] as String,
      status: ReceiptStatus.fromValue(map['status'] as String),
      receivedAmount: (map['receivedAmount'] as num?)?.toDouble(),
      remainingAmount: (map['remainingAmount'] as num?)?.toDouble(),
      topUpOf: map['topUpOf'] as String?,
      note: map['note'] as String?,
      uploadedAt: parseFirestoreDate(map['uploadedAt'])!,
      reviewedAt: parseFirestoreDate(map['reviewedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'amount': amount,
      'monthIds': monthIds,
      'receiptUrl': receiptUrl,
      'status': status.value,
      'receivedAmount': receivedAmount,
      'remainingAmount': remainingAmount,
      'topUpOf': topUpOf,
      'note': note,
      'uploadedAt': uploadedAt,
      'reviewedAt': reviewedAt,
    };
  }

  Receipt copyWith({
    ReceiptStatus? status,
    double? receivedAmount,
    double? remainingAmount,
    String? note,
    DateTime? reviewedAt,
  }) {
    return Receipt(
      id: id,
      amount: amount,
      monthIds: monthIds,
      receiptUrl: receiptUrl,
      status: status ?? this.status,
      receivedAmount: receivedAmount ?? this.receivedAmount,
      remainingAmount: remainingAmount ?? this.remainingAmount,
      topUpOf: topUpOf,
      note: note ?? this.note,
      uploadedAt: uploadedAt,
      reviewedAt: reviewedAt ?? this.reviewedAt,
    );
  }
}

/// Sözleşmenin ödeme kayıtları: ay özetleri ve dekontlar.
class PaymentLedger {
  const PaymentLedger({this.payments = const [], this.receipts = const []});

  final List<Payment> payments;
  final List<Receipt> receipts;

  Receipt? receiptById(String? id) {
    if (id == null) return null;
    for (final Receipt receipt in receipts) {
      if (receipt.id == id) return receipt;
    }
    return null;
  }
}

/// Sözleşmeden hesaplanan bir kira dönemi (ay), kaydı ve dekontları.
class PaymentPeriod {
  const PaymentPeriod({
    required this.monthId,
    required this.dueDate,
    required this.amount,
    this.record,
    this.currentReceipt,
    this.receipts = const [],
  });

  final String monthId;
  final DateTime dueDate;
  final double amount;

  /// `payments/{monthId}` belgesi; yoksa ay henüz ödenmemiştir.
  final Payment? record;

  /// Ayın güncel dekontu (bekleyen, eksik veya onaylanan).
  final Receipt? currentReceipt;

  /// Bu ayı kapsayan tüm dekontlar, eskiden yeniye (reddedilenler dahil).
  final List<Receipt> receipts;

  PaymentStatus get status => record?.status ?? PaymentStatus.unpaid;

  /// Eksik ödemede kiracının tamamlaması gereken tutar.
  double? get remainingAmount =>
      status == PaymentStatus.short ? currentReceipt?.remainingAmount : null;

  /// Son reddedilen dekont (ay ödenmemişse kiracıya nedeni gösterilir).
  Receipt? get lastRejected {
    for (final Receipt receipt in receipts.reversed) {
      if (receipt.status == ReceiptStatus.rejected) return receipt;
    }
    return null;
  }

  /// Son ödeme günü geçti ve ay tamamen ödenmedi / dekontu beklemiyor.
  bool isOverdue(DateTime now) =>
      (status == PaymentStatus.unpaid || status == PaymentStatus.short) &&
      DateTime(now.year, now.month, now.day).isAfter(dueDate);
}

/// `yyyy-MM` biçiminde ay kimliği.
String monthIdOf(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}';

/// Sözleşmenin kira dönemleri: başlangıç ile bitiş arasındaki her ayın
/// ödeme günü (`paymentDay`, 1–28) bir dönemdir. Ödeme günü başlangıçtan
/// önce kalan ilk ay ve bitişte/sonrasında kalan ay dahil edilmez. Örnek:
/// 01.03.2026 – 01.03.2027, ödeme günü 5 → Mart 2026 … Şubat 2027 (12 ay).
List<PaymentPeriod> buildPaymentPeriods(
  Contract contract, {
  PaymentLedger ledger = const PaymentLedger(),
}) {
  final Map<String, Payment> byMonth = {
    for (final Payment payment in ledger.payments) payment.monthId: payment,
  };
  final List<Receipt> sortedReceipts = [...ledger.receipts]
    ..sort((a, b) => a.uploadedAt.compareTo(b.uploadedAt));
  final DateTime start = _day(contract.startDate);
  final DateTime end = _day(contract.endDate);

  final List<PaymentPeriod> periods = [];
  DateTime month = DateTime(start.year, start.month);
  while (!month.isAfter(end)) {
    final DateTime due = DateTime(month.year, month.month, contract.paymentDay);
    if (!due.isBefore(start) && due.isBefore(end)) {
      final String id = monthIdOf(due);
      final Payment? record = byMonth[id];
      periods.add(
        PaymentPeriod(
          monthId: id,
          dueDate: due,
          amount: contract.monthlyRent,
          record: record,
          currentReceipt: ledger.receiptById(record?.receiptId),
          receipts: [
            for (final Receipt receipt in sortedReceipts)
              if (receipt.monthIds.contains(id)) receipt,
          ],
        ),
      );
    }
    month = DateTime(month.year, month.month + 1);
  }
  return periods;
}

/// [startMonthId]'den başlayarak art arda kaç ödenmemiş ay var (en fazla
/// [maxMonthsPerReceipt])? Kiracıya sunulan "kaç aylık ödüyorsunuz"
/// seçenekleri bu sayı kadardır.
int payableMonthCount(List<PaymentPeriod> periods, String startMonthId) {
  final int start = periods.indexWhere((p) => p.monthId == startMonthId);
  if (start == -1) return 0;
  int count = 0;
  for (int i = start; i < periods.length && count < maxMonthsPerReceipt; i++) {
    if (periods[i].status != PaymentStatus.unpaid) break;
    count++;
  }
  return count;
}

DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

/// Firestore `Timestamp`, `DateTime` (mock), ISO metin veya `null`.
DateTime? parseFirestoreDate(Object? value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.parse(value);
  throw ArgumentError('Unsupported date value: $value');
}
