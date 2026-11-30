import '../../../core/utils/formatters.dart';
import '../../auth/domain/app_user.dart';
import '../domain/contract.dart';
import '../domain/eviction_commitment.dart';
import 'contract_repository.dart';

/// Tahliye taahhütnamelerinin soyut arayüzü. Uygulamada
/// `FirebaseEvictionRepository`, testlerde ve demo modunda
/// `MockEvictionRepository` kullanılır.
///
/// Akış: ev sahibi imzalayıp talep eder → kiracı imzalar veya itiraz eder
/// → itirazda ev sahibi tarihi düzeltip yeniden imzalayarak gönderir ya da
/// talebi iptal eder. Her sürümü iki taraf da baştan imzalar.
/// Tüm işlemler hata olursa Türkçe mesajlı [ContractException] fırlatır.
abstract class EvictionRepository {
  /// Sözleşmenin tahliye taahhütnamesini canlı dinler; yoksa `null`.
  Stream<EvictionCommitment?> watchCommitment(String contractId);

  /// Ev sahibi talebi: yeni talep açar veya itiraz edilmiş / iptal edilmiş
  /// talebi yeni tarihle yeniden gönderir. Ev sahibinin imzası
  /// ([landlordSignUrl]) her gönderimde yeniden alınır. Kurallar:
  /// [checkCanRequestEviction].
  Future<EvictionCommitment> requestCommitment({
    required Contract contract,
    required AppUser landlord,
    required DateTime evictionDate,
    required String landlordSignUrl,
  });

  /// Kiracı imzası; taahhüt tarihi imza günüdür. Kurallar:
  /// [checkCanRespondToEviction].
  Future<EvictionCommitment> signCommitment({
    required Contract contract,
    required AppUser tenant,
    required String tenantSignUrl,
  });

  /// Kiracı itirazı: not ev sahibine iletilir. Kurallar:
  /// [checkCanRespondToEviction] ve `validateObjection`.
  Future<EvictionCommitment> objectToCommitment({
    required Contract contract,
    required AppUser tenant,
    required String objection,
  });

  /// Ev sahibi, kiracı imzalamadan talebi iptal eder. Kurallar:
  /// [checkCanCancelEviction].
  Future<EvictionCommitment> cancelRequest({
    required Contract contract,
    required AppUser landlord,
  });
}

// -----------------------------------------------------------------------------
// Kurallar. Firebase adımında aynı kurallar `firestore.rules` içinde de
// uygulanır; bu fonksiyonlar kullanıcıya genel yetki hatası yerine anlaşılır
// bir mesaj gösterilmesini sağlar.
// -----------------------------------------------------------------------------

/// Kiracının taşınmasından (kira başlangıcı veya sözleşmenin yürürlüğe
/// girdiği gün, hangisi daha geçse) sonra taahhütname talep edilebilmesi
/// için beklenen gün sayısı.
///
/// Türk Borçlar Kanunu m. 352'ye göre tahliye taahhüdü kiralananın
/// tesliminden sonra verilmelidir; sözleşmeyle aynı anda alınan taahhüt
/// mahkemede geçersiz sayılabilir. Kanunda sabit bir süre yoktur; 30 gün
/// uygulamanın koyduğu güvenlik payıdır (ekip kararı, 30.11.2026).
const int evictionWaitingDays = 30;

const String evictionOnlyActiveMessage =
    'Tahliye taahhütnamesi yalnızca aktif sözleşmeler için kullanılabilir.';
const String evictionOnlyLandlordMessage =
    'Tahliye taahhütnamesini yalnızca ev sahibi talep edebilir.';
const String evictionOnlyTenantMessage =
    'Bu talebe yalnızca sözleşmenin kiracısı yanıt verebilir.';
const String evictionAwaitingTenantMessage =
    'Talep zaten gönderildi; kiracının yanıtı bekleniyor.';
const String evictionAlreadySignedMessage =
    'Tahliye taahhütnamesi zaten imzalandı ve değiştirilemez.';
const String evictionNotRequestedMessage =
    'Yanıt bekleyen bir tahliye taahhütnamesi talebi yok.';
const String evictionNothingToCancelMessage = 'İptal edilecek bir talep yok.';
const String evictionDateInPastMessage =
    'Tahliye tarihi bugünden sonra olmalıdır.';

/// Bekleme süresi dolmadıysa gösterilir.
String evictionTooEarlyMessage(DateTime availableFrom) =>
    'Tahliye taahhütnamesi ${Formatters.date(availableFrom)} tarihinden '
    'itibaren gönderilebilir (kiracının taşınmasından $evictionWaitingDays '
    'gün sonra).';

/// Talebin gönderilebileceği ilk gün: kira başlangıcı ile sözleşmenin
/// yürürlüğe girdiği gün (ev sahibi imzası) arasından geç olanın
/// [evictionWaitingDays] gün sonrası.
DateTime evictionAvailableFrom(Contract contract) {
  final DateTime? activatedAt = contract.landlordSignedAt;
  DateTime moveIn = dateOnly(contract.startDate);
  if (activatedAt != null && dateOnly(activatedAt).isAfter(moveIn)) {
    moveIn = dateOnly(activatedAt);
  }
  return DateTime(moveIn.year, moveIn.month, moveIn.day + evictionWaitingDays);
}

/// Bekleme süresi doldu mu? [now] testlerde verilir.
bool isEvictionWindowOpen(Contract contract, {DateTime? now}) {
  return !dateOnly(now ?? DateTime.now())
      .isBefore(evictionAvailableFrom(contract));
}

/// Ev sahibi talep açabilir / yeniden gönderebilir mi? [existing] mevcut
/// kayıttır (yoksa `null`).
void checkCanRequestEviction(
  Contract contract, {
  required EvictionCommitment? existing,
  required String userId,
  required DateTime evictionDate,
  DateTime? now,
}) {
  if (contract.status != ContractStatus.active) {
    throw const ContractException(evictionOnlyActiveMessage);
  }
  if (userId != contract.landlordId) {
    throw const ContractException(evictionOnlyLandlordMessage);
  }
  switch (existing?.status) {
    case EvictionStatus.requested:
      throw const ContractException(evictionAwaitingTenantMessage);
    case EvictionStatus.signed:
      throw const ContractException(evictionAlreadySignedMessage);
    case null:
    case EvictionStatus.objected:
    case EvictionStatus.cancelled:
      break;
  }
  final DateTime today = dateOnly(now ?? DateTime.now());
  if (!isEvictionWindowOpen(contract, now: today)) {
    throw ContractException(
      evictionTooEarlyMessage(evictionAvailableFrom(contract)),
    );
  }
  if (!dateOnly(evictionDate).isAfter(today)) {
    throw const ContractException(evictionDateInPastMessage);
  }
}

/// Kiracı talebe yanıt verebilir mi (imza veya itiraz)?
void checkCanRespondToEviction(
  Contract contract, {
  required EvictionCommitment? existing,
  required String userId,
}) {
  if (contract.status != ContractStatus.active) {
    throw const ContractException(evictionOnlyActiveMessage);
  }
  // Kiracı sözleşmeyi imzalarken `tenantId` yazılır; bir kullanıcı hem ev
  // sahibi hem kiracı olabildiği için rol değil, bu sözleşmedeki yeri
  // kontrol edilir.
  if (contract.tenantId == null ||
      contract.tenantId != userId ||
      userId == contract.landlordId) {
    throw const ContractException(evictionOnlyTenantMessage);
  }
  if (existing?.status == EvictionStatus.signed) {
    throw const ContractException(evictionAlreadySignedMessage);
  }
  if (existing?.status != EvictionStatus.requested) {
    throw const ContractException(evictionNotRequestedMessage);
  }
}

/// Ev sahibi talebi iptal edebilir mi? Yalnızca imzalanmadıysa.
void checkCanCancelEviction(
  Contract contract, {
  required EvictionCommitment? existing,
  required String userId,
}) {
  if (userId != contract.landlordId) {
    throw const ContractException(evictionOnlyLandlordMessage);
  }
  switch (existing?.status) {
    case EvictionStatus.requested:
    case EvictionStatus.objected:
      return;
    case EvictionStatus.signed:
      throw const ContractException(evictionAlreadySignedMessage);
    case null:
    case EvictionStatus.cancelled:
      throw const ContractException(evictionNothingToCancelMessage);
  }
}

/// Saat bilgisini atar (yerel saatle gece yarısı).
DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);
