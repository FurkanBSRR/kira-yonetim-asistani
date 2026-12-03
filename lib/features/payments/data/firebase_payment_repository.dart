import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/services/firebase_error_messages.dart';
import '../../auth/domain/app_user.dart';
import '../../contracts/domain/contract.dart';
import '../domain/payment.dart';
import 'payment_repository.dart';

/// `contracts/{id}/payments/{monthId}` (ay özetleri) ve
/// `contracts/{id}/receipts/{receiptId}` (dekontlar) ile çalışan Firestore
/// deposu.
///
/// Her işlem önce güncel ay ve dekont kayıtlarını okuyup kuralları kontrol
/// eder, sonra dekontu ve kapsadığı ayları **aynı işlemde** (transaction)
/// yazar; böylece ay ile dekont hiçbir zaman birbirini tutmaz hale gelmez.
/// Aynı kurallar `firestore.rules` içinde de uygulanır. Zaman alanları
/// sunucu saatiyle yazılır.
class FirebasePaymentRepository implements PaymentRepository {
  FirebasePaymentRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _contract(String contractId) =>
      _firestore.collection('contracts').doc(contractId);

  CollectionReference<Map<String, dynamic>> _payments(String contractId) =>
      _contract(contractId).collection('payments');

  CollectionReference<Map<String, dynamic>> _receipts(String contractId) =>
      _contract(contractId).collection('receipts');

  /// Sunucu saati yerel kopyada henüz boş olabilir; o kısa sürede "şimdi".
  static Map<String, dynamic> _withTimes(
    Map<String, dynamic> data,
    List<String> fields,
  ) {
    final Map<String, dynamic> copy = {...data};
    for (final String field in fields) {
      copy[field] ??= DateTime.now();
    }
    return copy;
  }

  static Receipt _receiptFrom(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Receipt.fromMap(doc.id, _withTimes(doc.data()!, const ['uploadedAt']));

  @override
  Stream<PaymentLedger> watchLedger(String contractId) {
    List<Payment>? payments;
    List<Receipt>? receipts;
    final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>> subs =
        [];
    late final StreamController<PaymentLedger> controller;

    void emit() {
      if (payments == null || receipts == null) return;
      controller.add(PaymentLedger(payments: payments!, receipts: receipts!));
    }

    void onError(Object error, StackTrace stackTrace) {
      controller.addError(
        PaymentException(
          error is FirebaseException
              ? FirebaseErrorMessages.firestore(
                  error,
                  fallback: 'Ödemeler yüklenemedi. Lütfen tekrar deneyin.',
                )
              : 'Ödemeler yüklenemedi. Lütfen tekrar deneyin.',
        ),
        stackTrace,
      );
    }

    controller = StreamController<PaymentLedger>(
      onListen: () {
        subs.add(
          _payments(contractId).snapshots().listen((snapshot) {
            payments = [
              for (final doc in snapshot.docs)
                Payment.fromMap(doc.id, doc.data()),
            ];
            emit();
          }, onError: onError),
        );
        subs.add(
          _receipts(contractId).snapshots().listen((snapshot) {
            receipts = [for (final doc in snapshot.docs) _receiptFrom(doc)];
            emit();
          }, onError: onError),
        );
      },
      onCancel: () async {
        for (final sub in subs) {
          await sub.cancel();
        }
      },
    );
    return controller.stream;
  }

  /// İşlem içinde sözleşmenin güncel kayıtlarını okur (yalnızca ilgili
  /// aylar ve dekontlar).
  Future<PaymentLedger> _readLedger(
    Transaction transaction,
    String contractId, {
    Iterable<String> monthIds = const [],
    Iterable<String> receiptIds = const [],
  }) async {
    final List<Payment> payments = [];
    for (final String monthId in monthIds) {
      final snapshot = await transaction.get(
        _payments(contractId).doc(monthId),
      );
      if (snapshot.exists) {
        payments.add(Payment.fromMap(monthId, snapshot.data()!));
      }
    }
    final List<Receipt> receipts = [];
    for (final String receiptId in receiptIds) {
      final snapshot = await transaction.get(
        _receipts(contractId).doc(receiptId),
      );
      if (snapshot.exists) receipts.add(_receiptFrom(snapshot));
    }
    return PaymentLedger(payments: payments, receipts: receipts);
  }

  /// Ay özetinin yazılacak hali.
  Map<String, dynamic> _monthData(
    PaymentPeriod period,
    PaymentStatus status, {
    String? receiptId,
    bool setPaidAt = false,
  }) {
    return {
      'dueDate': period.dueDate,
      'amount': period.amount,
      'status': status.value,
      'receiptId': receiptId,
      'paidAt': setPaidAt ? FieldValue.serverTimestamp() : null,
    };
  }

  List<PaymentPeriod> _periodsFor(Contract contract, PaymentLedger ledger) =>
      buildPaymentPeriods(contract, ledger: ledger);

  @override
  Future<Receipt> uploadReceipt({
    required Contract contract,
    required AppUser tenant,
    required String startMonthId,
    required int monthCount,
    required String receiptUrl,
  }) {
    return _guard('Dekont yüklenemedi. Lütfen tekrar deneyin.', () async {
      // Okunacak aylar: başlangıçtan itibaren en fazla 6 dönem.
      final List<PaymentPeriod> all = buildPaymentPeriods(contract);
      final int start = all.indexWhere((p) => p.monthId == startMonthId);
      final Iterable<String> window = start == -1
          ? const []
          : all.skip(start).take(maxMonthsPerReceipt).map((p) => p.monthId);
      final DocumentReference<Map<String, dynamic>> receiptDoc = _receipts(
        contract.id,
      ).doc();

      await _firestore.runTransaction((transaction) async {
        final PaymentLedger ledger = await _readLedger(
          transaction,
          contract.id,
          monthIds: window,
        );
        final List<PaymentPeriod> covered = checkCanUploadReceipt(
          contract,
          _periodsFor(contract, ledger),
          userId: tenant.id,
          startMonthId: startMonthId,
          monthCount: monthCount,
        );
        transaction.set(receiptDoc, {
          'amount': contract.monthlyRent * monthCount,
          'monthIds': [for (final p in covered) p.monthId],
          'receiptUrl': receiptUrl,
          'status': ReceiptStatus.pending.value,
          'receivedAmount': null,
          'remainingAmount': null,
          'topUpOf': null,
          'note': null,
          'uploadedAt': FieldValue.serverTimestamp(),
          'reviewedAt': null,
        });
        for (final PaymentPeriod period in covered) {
          transaction.set(
            _payments(contract.id).doc(period.monthId),
            _monthData(period, PaymentStatus.pending, receiptId: receiptDoc.id),
          );
        }
      });
      return _receiptFrom(await receiptDoc.get());
    });
  }

  @override
  Future<Receipt> uploadTopUp({
    required Contract contract,
    required AppUser tenant,
    required String shortReceiptId,
    required String receiptUrl,
  }) {
    return _guard('Dekont yüklenemedi. Lütfen tekrar deneyin.', () async {
      final DocumentReference<Map<String, dynamic>> topUpDoc = _receipts(
        contract.id,
      ).doc();

      await _firestore.runTransaction((transaction) async {
        final PaymentLedger shortOnly = await _readLedger(
          transaction,
          contract.id,
          receiptIds: [shortReceiptId],
        );
        final Receipt? short = shortOnly.receiptById(shortReceiptId);
        final PaymentLedger ledger = await _readLedger(
          transaction,
          contract.id,
          monthIds: short?.monthIds ?? const [],
        );
        final List<PaymentPeriod> periods = _periodsFor(
          contract,
          PaymentLedger(
            payments: ledger.payments,
            receipts: shortOnly.receipts,
          ),
        );
        checkCanUploadTopUp(
          contract,
          short,
          userId: tenant.id,
          periods: periods,
        );
        transaction.set(topUpDoc, {
          'amount': short!.remainingAmount,
          'monthIds': short.monthIds,
          'receiptUrl': receiptUrl,
          'status': ReceiptStatus.pending.value,
          'receivedAmount': null,
          'remainingAmount': null,
          'topUpOf': short.id,
          'note': null,
          'uploadedAt': FieldValue.serverTimestamp(),
          'reviewedAt': null,
        });
        for (final PaymentPeriod period in periods) {
          if (short.monthIds.contains(period.monthId)) {
            transaction.set(
              _payments(contract.id).doc(period.monthId),
              _monthData(period, PaymentStatus.pending, receiptId: topUpDoc.id),
            );
          }
        }
      });
      return _receiptFrom(await topUpDoc.get());
    });
  }

  /// Ev sahibinin incelemesi: dekontu ve aylarını birlikte günceller.
  Future<Receipt> _review({
    required Contract contract,
    required AppUser landlord,
    required String receiptId,
    required String fallback,
    required void Function(Receipt receipt) validate,
    required Map<String, Object?> Function(Receipt receipt) receiptChanges,
    required PaymentStatus Function(Receipt receipt) monthStatus,
    required String? Function(Receipt receipt) monthReceiptId,
    bool setPaidAt = false,
  }) {
    return _guard(fallback, () async {
      final DocumentReference<Map<String, dynamic>> receiptDoc = _receipts(
        contract.id,
      ).doc(receiptId);

      await _firestore.runTransaction((transaction) async {
        final PaymentLedger receiptOnly = await _readLedger(
          transaction,
          contract.id,
          receiptIds: [receiptId],
        );
        final Receipt? receipt = receiptOnly.receiptById(receiptId);
        checkCanReviewReceipt(contract, receipt, userId: landlord.id);
        validate(receipt!);
        final PaymentLedger ledger = await _readLedger(
          transaction,
          contract.id,
          monthIds: receipt.monthIds,
        );

        transaction.update(receiptDoc, {
          ...receiptChanges(receipt),
          'reviewedAt': FieldValue.serverTimestamp(),
        });
        for (final PaymentPeriod period in _periodsFor(contract, ledger)) {
          if (receipt.monthIds.contains(period.monthId)) {
            transaction.set(
              _payments(contract.id).doc(period.monthId),
              _monthData(
                period,
                monthStatus(receipt),
                receiptId: monthReceiptId(receipt),
                setPaidAt: setPaidAt,
              ),
            );
          }
        }
      });
      return _receiptFrom(await receiptDoc.get());
    });
  }

  @override
  Future<Receipt> confirmReceipt({
    required Contract contract,
    required AppUser landlord,
    required String receiptId,
  }) {
    return _review(
      contract: contract,
      landlord: landlord,
      receiptId: receiptId,
      fallback: 'Ödeme onaylanamadı. Lütfen tekrar deneyin.',
      validate: (_) {},
      receiptChanges: (_) => {'status': ReceiptStatus.confirmed.value},
      monthStatus: (_) => PaymentStatus.paid,
      monthReceiptId: (receipt) => receipt.id,
      setPaidAt: true,
    );
  }

  @override
  Future<Receipt> markShort({
    required Contract contract,
    required AppUser landlord,
    required String receiptId,
    required double receivedAmount,
    String? note,
  }) {
    final String? trimmed = note?.trim();
    return _review(
      contract: contract,
      landlord: landlord,
      receiptId: receiptId,
      fallback: 'Eksik ödeme kaydedilemedi. Lütfen tekrar deneyin.',
      validate: (receipt) => checkReceivedAmount(receipt, receivedAmount),
      receiptChanges: (receipt) => {
        'status': ReceiptStatus.short.value,
        'receivedAmount': receivedAmount,
        'remainingAmount': receipt.amount - receivedAmount,
        'note': trimmed == null || trimmed.isEmpty ? null : trimmed,
      },
      monthStatus: (_) => PaymentStatus.short,
      monthReceiptId: (receipt) => receipt.id,
    );
  }

  @override
  Future<Receipt> rejectReceipt({
    required Contract contract,
    required AppUser landlord,
    required String receiptId,
    required String note,
  }) {
    return _review(
      contract: contract,
      landlord: landlord,
      receiptId: receiptId,
      fallback: 'Dekont reddedilemedi. Lütfen tekrar deneyin.',
      validate: (_) {
        final String? error = validateRejectionNote(note);
        if (error != null) throw PaymentException(error);
      },
      receiptChanges: (_) => {
        'status': ReceiptStatus.rejected.value,
        'note': note.trim(),
      },
      // Reddedilen tamamlama dekontunda ay önceki eksik dekonta döner.
      monthStatus: (receipt) =>
          receipt.isTopUp ? PaymentStatus.short : PaymentStatus.unpaid,
      monthReceiptId: (receipt) => receipt.topUpOf,
    );
  }

  @override
  Future<Payment> markPaidInCash({
    required Contract contract,
    required AppUser landlord,
    required String monthId,
  }) {
    return _guard('Ödeme işaretlenemedi. Lütfen tekrar deneyin.', () async {
      final DocumentReference<Map<String, dynamic>> monthDoc = _payments(
        contract.id,
      ).doc(monthId);
      await _firestore.runTransaction((transaction) async {
        final PaymentLedger ledger = await _readLedger(
          transaction,
          contract.id,
          monthIds: [monthId],
        );
        PaymentPeriod? period;
        for (final PaymentPeriod p in _periodsFor(contract, ledger)) {
          if (p.monthId == monthId) period = p;
        }
        checkCanMarkPaidInCash(contract, period, userId: landlord.id);
        transaction.set(
          monthDoc,
          _monthData(period!, PaymentStatus.paid, setPaidAt: true),
        );
      });
      final snapshot = await monthDoc.get();
      return Payment.fromMap(
        monthId,
        _withTimes(snapshot.data()!, const ['paidAt']),
      );
    });
  }

  /// Firebase hatalarını Türkçe [PaymentException]'a çevirir.
  static Future<T> _guard<T>(
    String fallback,
    Future<T> Function() action,
  ) async {
    try {
      return await action();
    } on PaymentException {
      rethrow;
    } on FirebaseException catch (e) {
      throw PaymentException(
        FirebaseErrorMessages.firestore(e, fallback: fallback),
      );
    }
  }
}
