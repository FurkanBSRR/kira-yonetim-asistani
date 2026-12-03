import 'dart:async';

import '../../../core/constants/mock_data.dart';
import '../../auth/domain/app_user.dart';
import '../../contracts/domain/contract.dart';
import '../domain/payment.dart';
import 'payment_repository.dart';

/// [MockData] ödeme kayıtlarıyla başlayan, bellekte çalışan sahte depo.
class MockPaymentRepository implements PaymentRepository {
  MockPaymentRepository({
    this.delay = const Duration(milliseconds: 500),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    MockData.payments.forEach((contractId, months) {
      months.forEach((monthId, map) {
        _payments.putIfAbsent(contractId, () => {})[monthId] = Payment.fromMap(
          monthId,
          map,
        );
      });
    });
    MockData.receipts.forEach((contractId, receipts) {
      receipts.forEach((receiptId, map) {
        _receipts.putIfAbsent(contractId, () => {})[receiptId] =
            Receipt.fromMap(receiptId, map);
      });
    });
  }

  /// Ağ gecikmesini taklit eder. Testlerde `Duration.zero` verilir.
  final Duration delay;

  /// "Şimdi"yi belirler; testlerde sabit bir tarih verilir.
  final DateTime Function() _clock;

  /// contractId → monthId / receiptId → kayıt.
  final Map<String, Map<String, Payment>> _payments = {};
  final Map<String, Map<String, Receipt>> _receipts = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _nextId = 1;

  PaymentLedger _ledger(String contractId) => PaymentLedger(
    payments: List.unmodifiable(_payments[contractId]?.values ?? const []),
    receipts: List.unmodifiable(_receipts[contractId]?.values ?? const []),
  );

  List<PaymentPeriod> _periods(Contract contract) =>
      buildPaymentPeriods(contract, ledger: _ledger(contract.id));

  @override
  Stream<PaymentLedger> watchLedger(String contractId) {
    late final StreamController<PaymentLedger> controller;
    StreamSubscription<void>? subscription;

    controller = StreamController<PaymentLedger>(
      onListen: () {
        controller.add(_ledger(contractId));
        subscription = _changes.stream.listen(
          (_) => controller.add(_ledger(contractId)),
          onDone: controller.close,
        );
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<Receipt> uploadReceipt({
    required Contract contract,
    required AppUser tenant,
    required String startMonthId,
    required int monthCount,
    required String receiptUrl,
  }) async {
    await Future<void>.delayed(delay);
    final List<PaymentPeriod> covered = checkCanUploadReceipt(
      contract,
      _periods(contract),
      userId: tenant.id,
      startMonthId: startMonthId,
      monthCount: monthCount,
    );

    final Receipt receipt = Receipt(
      id: 'receipt_${_nextId++}',
      amount: contract.monthlyRent * monthCount,
      monthIds: [for (final PaymentPeriod p in covered) p.monthId],
      receiptUrl: receiptUrl,
      status: ReceiptStatus.pending,
      uploadedAt: _clock(),
    );
    _saveReceipt(contract.id, receipt);
    for (final PaymentPeriod period in covered) {
      _savePayment(
        contract.id,
        _month(period, PaymentStatus.pending, receiptId: receipt.id),
      );
    }
    _notify();
    return receipt;
  }

  @override
  Future<Receipt> uploadTopUp({
    required Contract contract,
    required AppUser tenant,
    required String shortReceiptId,
    required String receiptUrl,
  }) async {
    await Future<void>.delayed(delay);
    final Receipt? short = _receipts[contract.id]?[shortReceiptId];
    final List<PaymentPeriod> periods = _periods(contract);
    checkCanUploadTopUp(contract, short, userId: tenant.id, periods: periods);

    final Receipt topUp = Receipt(
      id: 'receipt_${_nextId++}',
      // Tamamlama dekontu tam olarak kalan tutarı öder.
      amount: short!.remainingAmount!,
      monthIds: short.monthIds,
      receiptUrl: receiptUrl,
      status: ReceiptStatus.pending,
      topUpOf: short.id,
      uploadedAt: _clock(),
    );
    _saveReceipt(contract.id, topUp);
    _setMonths(
      contract,
      periods,
      short.monthIds,
      PaymentStatus.pending,
      topUp.id,
    );
    _notify();
    return topUp;
  }

  @override
  Future<Receipt> confirmReceipt({
    required Contract contract,
    required AppUser landlord,
    required String receiptId,
  }) async {
    await Future<void>.delayed(delay);
    final Receipt? receipt = _receipts[contract.id]?[receiptId];
    checkCanReviewReceipt(contract, receipt, userId: landlord.id);

    final DateTime now = _clock();
    final Receipt confirmed = receipt!.copyWith(
      status: ReceiptStatus.confirmed,
      reviewedAt: now,
    );
    _saveReceipt(contract.id, confirmed);
    _setMonths(
      contract,
      _periods(contract),
      receipt.monthIds,
      PaymentStatus.paid,
      receipt.id,
      paidAt: now,
    );
    _notify();
    return confirmed;
  }

  @override
  Future<Receipt> markShort({
    required Contract contract,
    required AppUser landlord,
    required String receiptId,
    required double receivedAmount,
    String? note,
  }) async {
    await Future<void>.delayed(delay);
    final Receipt? receipt = _receipts[contract.id]?[receiptId];
    checkCanReviewReceipt(contract, receipt, userId: landlord.id);
    checkReceivedAmount(receipt!, receivedAmount);

    final String? trimmed = note?.trim();
    final Receipt short = receipt.copyWith(
      status: ReceiptStatus.short,
      receivedAmount: receivedAmount,
      remainingAmount: receipt.amount - receivedAmount,
      note: trimmed == null || trimmed.isEmpty ? null : trimmed,
      reviewedAt: _clock(),
    );
    _saveReceipt(contract.id, short);
    _setMonths(
      contract,
      _periods(contract),
      receipt.monthIds,
      PaymentStatus.short,
      receipt.id,
    );
    _notify();
    return short;
  }

  @override
  Future<Receipt> rejectReceipt({
    required Contract contract,
    required AppUser landlord,
    required String receiptId,
    required String note,
  }) async {
    await Future<void>.delayed(delay);
    final Receipt? receipt = _receipts[contract.id]?[receiptId];
    checkCanReviewReceipt(contract, receipt, userId: landlord.id);
    final String? error = validateRejectionNote(note);
    if (error != null) throw PaymentException(error);

    final Receipt rejected = receipt!.copyWith(
      status: ReceiptStatus.rejected,
      note: note.trim(),
      reviewedAt: _clock(),
    );
    _saveReceipt(contract.id, rejected);
    // Reddedilen tamamlama dekontunda ay yine "eksik ödeme"ye (önceki
    // eksik dekonta) döner; ilk dekontta ay ödenmemiş olur.
    final List<PaymentPeriod> periods = _periods(contract);
    if (receipt.isTopUp) {
      _setMonths(
        contract,
        periods,
        receipt.monthIds,
        PaymentStatus.short,
        receipt.topUpOf,
      );
    } else {
      _setMonths(
        contract,
        periods,
        receipt.monthIds,
        PaymentStatus.unpaid,
        null,
      );
    }
    _notify();
    return rejected;
  }

  @override
  Future<Payment> markPaidInCash({
    required Contract contract,
    required AppUser landlord,
    required String monthId,
  }) async {
    await Future<void>.delayed(delay);
    PaymentPeriod? period;
    for (final PaymentPeriod p in _periods(contract)) {
      if (p.monthId == monthId) period = p;
    }
    checkCanMarkPaidInCash(contract, period, userId: landlord.id);

    final Payment paid = _month(period!, PaymentStatus.paid, paidAt: _clock());
    _savePayment(contract.id, paid);
    _notify();
    return paid;
  }

  // ---------------------------------------------------------------------------

  static Payment _month(
    PaymentPeriod period,
    PaymentStatus status, {
    String? receiptId,
    DateTime? paidAt,
  }) {
    return Payment(
      monthId: period.monthId,
      dueDate: period.dueDate,
      amount: period.amount,
      status: status,
      receiptId: receiptId,
      paidAt: paidAt,
    );
  }

  void _setMonths(
    Contract contract,
    List<PaymentPeriod> periods,
    List<String> monthIds,
    PaymentStatus status,
    String? receiptId, {
    DateTime? paidAt,
  }) {
    for (final PaymentPeriod period in periods) {
      if (monthIds.contains(period.monthId)) {
        _savePayment(
          contract.id,
          _month(period, status, receiptId: receiptId, paidAt: paidAt),
        );
      }
    }
  }

  void _saveReceipt(String contractId, Receipt receipt) {
    _receipts.putIfAbsent(contractId, () => {})[receipt.id] = receipt;
  }

  void _savePayment(String contractId, Payment payment) {
    _payments.putIfAbsent(contractId, () => {})[payment.monthId] = payment;
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  /// Provider kapatıldığında akışı serbest bırakır.
  void dispose() {
    _changes.close();
  }
}
