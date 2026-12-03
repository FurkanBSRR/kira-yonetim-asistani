import '../../../core/utils/formatters.dart';
import '../../auth/domain/app_user.dart';
import '../../contracts/domain/contract.dart';
import '../domain/payment.dart';

/// Kira ödemelerinin soyut arayüzü: ay özetleri
/// (`contracts/{id}/payments/{monthId}`) ve dekontlar
/// (`contracts/{id}/receipts/{receiptId}`). Uygulamada
/// `FirebasePaymentRepository`, testlerde ve demo modunda
/// `MockPaymentRepository` kullanılır.
///
/// Kısmi ödeme yoktur: kiracı kira tutarının katını (1–6 ay) öder. Ev
/// sahibi dekontu onaylar, "eksik ödeme" olarak işaretler (kiracı tam
/// kalanı tamamlar) veya nedenini yazarak reddeder (para gelmedi). Elden
/// ödemede dekontsuz ayı "ödendi" işaretleyebilir. Tüm işlemler hata
/// olursa Türkçe mesajlı [PaymentException] fırlatır.
abstract class PaymentRepository {
  /// Sözleşmenin ödeme kayıtlarını (ay özetleri + dekontlar) canlı dinler.
  Stream<PaymentLedger> watchLedger(String contractId);

  /// Kiracı, [startMonthId]'den başlayan [monthCount] ay için dekont yükler
  /// (tutar = kira × ay sayısı). [receiptUrl] base64 `data:` adresidir.
  Future<Receipt> uploadReceipt({
    required Contract contract,
    required AppUser tenant,
    required String startMonthId,
    required int monthCount,
    required String receiptUrl,
  });

  /// Kiracı, eksik ödeme olarak işaretlenen dekontun kalanını öder.
  Future<Receipt> uploadTopUp({
    required Contract contract,
    required AppUser tenant,
    required String shortReceiptId,
    required String receiptUrl,
  });

  /// Ev sahibi dekontu onaylar; kapsadığı aylar ödendi olur.
  Future<Receipt> confirmReceipt({
    required Contract contract,
    required AppUser landlord,
    required String receiptId,
  });

  /// Ev sahibi dekontu "eksik ödeme" olarak işaretler: hesabına gelen
  /// tutarı ([receivedAmount]) yazar, kiracı kalanı tamamlar.
  Future<Receipt> markShort({
    required Contract contract,
    required AppUser landlord,
    required String receiptId,
    required double receivedAmount,
    String? note,
  });

  /// Ev sahibi dekontu reddeder (para gelmedi, yanlış hesap, okunamıyor…).
  /// Neden ([note]) zorunludur.
  Future<Receipt> rejectReceipt({
    required Contract contract,
    required AppUser landlord,
    required String receiptId,
    required String note,
  });

  /// Ev sahibi elden aldığı kirayı işaretler (dekontsuz, yalnızca
  /// ödenmemiş ay).
  Future<Payment> markPaidInCash({
    required Contract contract,
    required AppUser landlord,
    required String monthId,
  });
}

/// Ödeme işlemi hatası. [message] kullanıcıya gösterilebilecek Türkçe
/// bir metindir.
class PaymentException implements Exception {
  const PaymentException(this.message);

  final String message;

  @override
  String toString() => 'PaymentException: $message';
}

// -----------------------------------------------------------------------------
// Kurallar. Firebase adımında aynı kurallar `firestore.rules` içinde de
// uygulanır; bu fonksiyonlar kullanıcıya anlaşılır mesaj gösterilmesini
// sağlar.
// -----------------------------------------------------------------------------

const int minRejectionLength = 10;
const int maxRejectionLength = 500;

const String paymentsOnlyActiveMessage =
    'Ödemeler yalnızca aktif veya süresi dolmuş sözleşmelerde takip edilir.';
const String onlyTenantUploadsMessage =
    'Dekontu yalnızca sözleşmenin kiracısı yükleyebilir.';
const String onlyLandlordReviewsMessage =
    'Dekontu yalnızca ev sahibi inceleyebilir.';
const String unknownPeriodMessage = 'Bu ay sözleşme süresinde değil.';
const String monthsNotPayableMessage =
    'Seçilen ayların hepsi ödenmemiş olmalı. Lütfen ay sayısını kontrol edin.';
const String receiptNotPendingMessage = 'Bu dekont onay beklemiyor.';
const String receiptNotShortMessage =
    'Bu dekont için tamamlanacak bir eksik ödeme yok.';
const String cashOnlyUnpaidMessage =
    'Elden ödeme yalnızca ödenmemiş bir ay için işaretlenebilir.';
const String receiptNotFoundMessage = 'Dekont bulunamadı.';

String receivedAmountInvalidMessage(double amount) =>
    'Gelen tutar 0 ile ${Formatters.currency(amount)} arasında olmalıdır '
    '(tamamı geldiyse "Onayla" seçin).';

/// Ret nedenini doğrular; geçersizse Türkçe mesaj, geçerliyse `null`.
String? validateRejectionNote(String? text) {
  final String value = text?.trim() ?? '';
  if (value.length < minRejectionLength) {
    return 'Lütfen ret nedenini en az $minRejectionLength karakterle yazın.';
  }
  if (value.length > maxRejectionLength) {
    return 'Ret nedeni en fazla $maxRejectionLength karakter olabilir.';
  }
  return null;
}

void _checkContractOpen(Contract contract) {
  if (contract.status != ContractStatus.active &&
      contract.status != ContractStatus.expired) {
    throw const PaymentException(paymentsOnlyActiveMessage);
  }
}

void _checkTenant(Contract contract, String userId) {
  // Bir kullanıcı hem ev sahibi hem kiracı olabildiği için rol değil,
  // bu sözleşmedeki yeri kontrol edilir.
  if (contract.tenantId == null ||
      contract.tenantId != userId ||
      userId == contract.landlordId) {
    throw const PaymentException(onlyTenantUploadsMessage);
  }
}

void _checkLandlord(Contract contract, String userId) {
  if (userId != contract.landlordId) {
    throw const PaymentException(onlyLandlordReviewsMessage);
  }
}

/// Kiracı [startMonthId]'den başlayan [monthCount] aylık dekont
/// yükleyebilir mi? Seçilen aylar art arda ve ödenmemiş olmalı.
/// Kapsanan dönemleri döndürür.
List<PaymentPeriod> checkCanUploadReceipt(
  Contract contract,
  List<PaymentPeriod> periods, {
  required String userId,
  required String startMonthId,
  required int monthCount,
}) {
  _checkContractOpen(contract);
  _checkTenant(contract, userId);
  final int start = periods.indexWhere((p) => p.monthId == startMonthId);
  if (start == -1) throw const PaymentException(unknownPeriodMessage);
  if (monthCount < 1 || monthCount > payableMonthCount(periods, startMonthId)) {
    throw const PaymentException(monthsNotPayableMessage);
  }
  return periods.sublist(start, start + monthCount);
}

/// Kiracı bu eksik dekontu tamamlayabilir mi?
void checkCanUploadTopUp(
  Contract contract,
  Receipt? shortReceipt, {
  required String userId,
  required List<PaymentPeriod> periods,
}) {
  _checkContractOpen(contract);
  _checkTenant(contract, userId);
  if (shortReceipt == null || shortReceipt.status != ReceiptStatus.short) {
    throw const PaymentException(receiptNotShortMessage);
  }
  // Ayların güncel dekontu hâlâ bu eksik dekont olmalı (zaten tamamlama
  // yüklendiyse ikincisi yüklenemez).
  for (final PaymentPeriod period in periods) {
    if (shortReceipt.monthIds.contains(period.monthId) &&
        (period.status != PaymentStatus.short ||
            period.record?.receiptId != shortReceipt.id)) {
      throw const PaymentException(receiptNotShortMessage);
    }
  }
}

/// Ev sahibi bu dekontu inceleyebilir mi (onay, eksik, ret)?
void checkCanReviewReceipt(
  Contract contract,
  Receipt? receipt, {
  required String userId,
}) {
  _checkContractOpen(contract);
  _checkLandlord(contract, userId);
  if (receipt == null) throw const PaymentException(receiptNotFoundMessage);
  if (receipt.status != ReceiptStatus.pending) {
    throw const PaymentException(receiptNotPendingMessage);
  }
}

/// Eksik ödemede gelen tutar: 0'dan büyük, dekont tutarından küçük.
void checkReceivedAmount(Receipt receipt, double receivedAmount) {
  if (receivedAmount <= 0 || receivedAmount >= receipt.amount) {
    throw PaymentException(receivedAmountInvalidMessage(receipt.amount));
  }
}

/// Ev sahibi bu ayı elden ödendi olarak işaretleyebilir mi?
void checkCanMarkPaidInCash(
  Contract contract,
  PaymentPeriod? period, {
  required String userId,
}) {
  _checkContractOpen(contract);
  _checkLandlord(contract, userId);
  if (period == null) throw const PaymentException(unknownPeriodMessage);
  if (period.status != PaymentStatus.unpaid) {
    throw const PaymentException(cashOnlyUnpaidMessage);
  }
}
