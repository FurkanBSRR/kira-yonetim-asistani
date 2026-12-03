import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/services/receipt_encoder.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../../contracts/domain/contract.dart';
import '../data/firebase_payment_repository.dart';
import '../data/mock_payment_repository.dart';
import '../data/payment_repository.dart';
import '../data/receipt_picker.dart';
import '../domain/payment.dart';

/// Ödeme deposu: varsayılan Firestore, `--dart-define=USE_MOCK=true` ile
/// sahte depo. Testlerde `MockPaymentRepository` ile değiştirilir.
final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  if (ref.watch(appUseMockProvider)) {
    final MockPaymentRepository repository = MockPaymentRepository();
    ref.onDispose(repository.dispose);
    return repository;
  }
  return FirebasePaymentRepository();
});

/// Dekont seçici (kamera, galeri, PDF). Testlerde sahte seçici verilir.
final receiptPickerProvider = Provider<ReceiptPicker>(
  (ref) => DeviceReceiptPicker(),
);

/// Sözleşmenin ödeme kayıtları (ay özetleri + dekontlar), canlı.
final paymentLedgerProvider = StreamProvider.autoDispose
    .family<PaymentLedger, String>((ref, contractId) {
      return ref.watch(paymentRepositoryProvider).watchLedger(contractId);
    });

/// Hata nesnesini kullanıcıya gösterilecek Türkçe mesaja çevirir.
String paymentErrorMessage(
  Object? error, {
  String fallback = 'İşlem tamamlanamadı. Lütfen tekrar deneyin.',
}) {
  if (error is PaymentException) return error.message;
  if (error is ReceiptException) return error.message;
  return fallback;
}

/// Ödeme işlemlerinin yükleniyor durumu. Hatalar çağırana fırlatılır;
/// ekran Türkçe SnackBar gösterir.
final paymentActionsProvider =
    AsyncNotifierProvider.autoDispose<PaymentActionsController, void>(
      PaymentActionsController.new,
    );

class PaymentActionsController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  PaymentRepository get _repository => ref.read(paymentRepositoryProvider);

  AppUser _currentUser() {
    final AppUser? user = ref.read(authStateChangesProvider).value;
    if (user == null) {
      throw const PaymentException(
        'Oturum bulunamadı. Lütfen tekrar giriş yapın.',
      );
    }
    return user;
  }

  /// Kiracı: dekontu doğrulayıp (tür, boyut) [monthCount] aylık ödeme
  /// olarak yükler.
  Future<Receipt> uploadReceipt({
    required Contract contract,
    required String startMonthId,
    required int monthCount,
    required Uint8List bytes,
  }) {
    return _run(
      () => _repository.uploadReceipt(
        contract: contract,
        tenant: _currentUser(),
        startMonthId: startMonthId,
        monthCount: monthCount,
        receiptUrl: encodeReceipt(bytes),
      ),
    );
  }

  /// Kiracı: eksik ödemenin kalanını tamamlar.
  Future<Receipt> uploadTopUp({
    required Contract contract,
    required String shortReceiptId,
    required Uint8List bytes,
  }) {
    return _run(
      () => _repository.uploadTopUp(
        contract: contract,
        tenant: _currentUser(),
        shortReceiptId: shortReceiptId,
        receiptUrl: encodeReceipt(bytes),
      ),
    );
  }

  Future<Receipt> confirm(Contract contract, String receiptId) {
    return _run(
      () => _repository.confirmReceipt(
        contract: contract,
        landlord: _currentUser(),
        receiptId: receiptId,
      ),
    );
  }

  Future<Receipt> markShort(
    Contract contract,
    String receiptId, {
    required double receivedAmount,
    String? note,
  }) {
    return _run(
      () => _repository.markShort(
        contract: contract,
        landlord: _currentUser(),
        receiptId: receiptId,
        receivedAmount: receivedAmount,
        note: note,
      ),
    );
  }

  Future<Receipt> reject(Contract contract, String receiptId, String note) {
    return _run(
      () => _repository.rejectReceipt(
        contract: contract,
        landlord: _currentUser(),
        receiptId: receiptId,
        note: note,
      ),
    );
  }

  Future<Payment> markPaidInCash(Contract contract, String monthId) {
    return _run(
      () => _repository.markPaidInCash(
        contract: contract,
        landlord: _currentUser(),
        monthId: monthId,
      ),
    );
  }

  Future<T> _run<T>(Future<T> Function() action) async {
    state = const AsyncLoading();
    try {
      final T result = await action();
      if (ref.mounted) state = const AsyncData(null);
      return result;
    } catch (error, stackTrace) {
      if (ref.mounted) state = AsyncError(error, stackTrace);
      rethrow;
    }
  }
}
