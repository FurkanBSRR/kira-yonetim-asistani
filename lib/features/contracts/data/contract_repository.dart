import '../../../core/utils/validators.dart';
import '../../auth/domain/app_user.dart';
import '../domain/contract.dart';

/// Sözleşme verilerinin soyut arayüzü. Uygulamada
/// `FirebaseContractRepository`, testlerde `MockContractRepository` kullanılır.
abstract class ContractRepository {
  /// Ev sahibinin tüm sözleşmeleri (taslaklar dahil), en yeni önce.
  Stream<List<Contract>> watchLandlordContracts(String landlordId);

  /// Kiracıya gönderilmiş sözleşmeler: `tenantEmail` eşleşen ve durumu
  /// `pending`, `active` veya `expired` olanlar. Taslaklar kiracıya
  /// görünmez.
  Stream<List<Contract>> watchTenantContracts(String tenantEmail);

  /// Yeni sözleşme kaydeder ve kimliği atanmış halini döndürür.
  /// [landlord] oturumdaki ev sahibinin güncel profilidir; ad, TC ve
  /// telefon buradan sözleşmeye kopyalanır (bkz. [withLandlordProfile]).
  Future<Contract> createContract(
    Contract contract, {
    required AppUser landlord,
  });

  /// Taslağı günceller (taslak olarak kaydetme veya "Kiracıya Gönder").
  /// Ev sahibi bilgileri her kayıtta [landlord] profilinden yeniden
  /// kopyalanır; sözleşme `pending` olunca kilitlendiği için o anda
  /// sabitlenir. Yalnızca taslaklar düzenlenebilir: kiracıya gönderilmiş,
  /// aktif veya süresi dolmuş sözleşmeler kilitlidir
  /// (bkz. [checkContractEditable]).
  Future<Contract> updateContract(
    Contract contract, {
    required AppUser landlord,
  });

  /// Kiracı imzası (imza sırasında ilk adım). [tenant] oturumdaki
  /// kullanıcının profilidir. İmza adresi, imza zamanı, `tenantId` ve
  /// kiracının ad/TC/telefonu yazılır; sözleşme `pending` kalır ve artık
  /// hiçbir maddesi değiştirilemez. Kurallar: [checkCanTenantSign].
  Future<Contract> signAsTenant({
    required String contractId,
    required AppUser tenant,
    required String signUrl,
  });

  /// Ev sahibi imzası (son adım). Sözleşme `active` olur ve kilitlenir.
  /// Kurallar: [checkCanLandlordSign].
  Future<Contract> signAsLandlord({
    required String contractId,
    required String landlordId,
    required String signUrl,
  });

  /// "Geri çek": kiracı henüz imzalamadıysa ev sahibi `pending` sözleşmeyi
  /// `draft` durumuna döndürür. Kurallar: [checkCanWithdraw].
  Future<Contract> withdrawToDraft({
    required String contractId,
    required String landlordId,
  });

  /// Süresi dolan sözleşmeyi `active` → `expired` yapar. Kilitli
  /// sözleşmenin tek değişebilen alanı durumdur; `updateContract` kilidi
  /// korunur. Sözleşmenin iki tarafı da çağırabilir (uygulama açılınca
  /// otomatik). Kurallar: [checkCanExpire].
  Future<Contract> markExpired({
    required String contractId,
    required String userId,
  });

  /// Kiracı itirazı: kiracı imzalamak yerine neye itiraz ettiğini yazar;
  /// sözleşme `draft` durumuna döner ve not (`tenantObjection`) ev sahibine
  /// görünür. Kurallar: [checkCanObjectToContract].
  Future<Contract> objectToContract({
    required String contractId,
    required AppUser tenant,
    required String objection,
  });
}

/// Sözleşme işlemi hatası. [message] kullanıcıya gösterilebilecek Türkçe
/// bir metindir.
class ContractException implements Exception {
  const ContractException(this.message);

  final String message;

  @override
  String toString() => 'ContractException: $message';
}

/// Kiracıya gönderilmiş sözleşme düzenlenmeye çalışıldığında gösterilir.
const String pendingContractLockedMessage =
    'Bu sözleşme kiracıya gönderildiği için düzenlenemez.';

/// Aktif veya süresi dolmuş sözleşme düzenlenmeye çalışıldığında gösterilir.
const String activeContractLockedMessage =
    'Bu sözleşme kilitli olduğu için düzenlenemez.';

/// Kayıttaki [currentStatus] düzenlemeye izin vermiyorsa Türkçe mesajlı
/// [ContractException] fırlatır. Yalnızca taslaklar düzenlenebilir; aynı
/// kural `firestore.rules` içinde de uygulanır. Böylece kullanıcı genel bir
/// yetki hatası yerine anlaşılır bir mesaj görür.
void checkContractEditable(ContractStatus currentStatus) {
  switch (currentStatus) {
    case ContractStatus.draft:
      return;
    case ContractStatus.pending:
      throw const ContractException(pendingContractLockedMessage);
    case ContractStatus.active:
    case ContractStatus.expired:
      throw const ContractException(activeContractLockedMessage);
  }
}

/// Arayüz doğrulamasına ek olarak veri katmanında da mevzuat kurallarını
/// uygular. Aynı kurallar `firestore.rules` içinde de kontrol edilir.
void checkContractBusinessRules(Contract contract) {
  if (Validators.isDepositOverLimit(
    deposit: contract.depositAmount,
    monthlyRent: contract.monthlyRent,
  )) {
    throw const ContractException(Validators.depositLimitMessage);
  }
  if (!contract.endDate.isAfter(contract.startDate)) {
    throw const ContractException(
      'Bitiş tarihi başlangıç tarihinden sonra olmalıdır.',
    );
  }
}

// -----------------------------------------------------------------------------
// İmza ve geri çekme kuralları (Faz 2). Firebase adımında aynı kurallar
// `firestore.rules` içinde uygulanacak; bu fonksiyonlar kullanıcıya genel
// yetki hatası yerine anlaşılır bir mesaj gösterilmesini sağlar.
// -----------------------------------------------------------------------------

const String contractNotOpenForSigningMessage =
    'Bu sözleşme imzaya açık değil.';
const String onlyTenantCanSignMessage =
    'Bu sözleşmeyi yalnızca kiracı imzalayabilir.';
const String ownContractAsTenantMessage =
    'Kendi sözleşmenizi kiracı olarak imzalayamazsınız.';
const String alreadySignedMessage = 'Bu sözleşmeyi zaten imzaladınız.';
const String onlyLandlordCanSignMessage =
    'Bu sözleşmeyi yalnızca ev sahibi imzalayabilir.';
const String tenantMustSignFirstMessage =
    'Önce kiracının sözleşmeyi imzalaması gerekir.';
const String onlyLandlordCanWithdrawMessage =
    'Sözleşmeyi yalnızca ev sahibi geri çekebilir.';
const String onlyPendingCanBeWithdrawnMessage =
    'Yalnızca imza bekleyen sözleşmeler geri çekilebilir.';
const String tenantSignedCannotWithdrawMessage =
    'Kiracı sözleşmeyi imzaladığı için geri çekilemez.';

/// Sözleşmeye ev sahibinin güncel profil bilgilerini kopyalar. Profil
/// başka bir kullanıcıya aitse (ör. bozuk çağrı) reddeder.
Contract withLandlordProfile(Contract contract, AppUser landlord) {
  if (landlord.id != contract.landlordId) {
    throw const ContractException(
      'Sözleşmeyi yalnızca ev sahibi kaydedebilir.',
    );
  }
  return contract.copyWith(
    landlordName: landlord.fullName,
    landlordTcNo: landlord.tcNo,
    landlordPhone: landlord.phone,
  );
}

/// Kiracı imzalayabilir mi? Bir kullanıcı hem ev sahibi hem kiracı
/// olabildiği için rol değil, bu sözleşmenin ev sahibi olup olmadığı
/// (`userId != landlordId`) kontrol edilir.
void checkCanTenantSign(
  Contract contract, {
  required String userId,
  required String userEmail,
}) {
  if (contract.status != ContractStatus.pending) {
    throw const ContractException(contractNotOpenForSigningMessage);
  }
  if (userId == contract.landlordId) {
    throw const ContractException(ownContractAsTenantMessage);
  }
  if (Contract.normalizeEmail(userEmail) != contract.tenantEmail) {
    throw const ContractException(onlyTenantCanSignMessage);
  }
  if (contract.isTenantSigned) {
    throw const ContractException(alreadySignedMessage);
  }
}

/// Ev sahibi imzalayabilir mi? Yalnızca kiracı imzaladıktan sonra.
void checkCanLandlordSign(Contract contract, {required String userId}) {
  if (userId != contract.landlordId) {
    throw const ContractException(onlyLandlordCanSignMessage);
  }
  if (contract.status != ContractStatus.pending) {
    throw const ContractException(contractNotOpenForSigningMessage);
  }
  if (!contract.isTenantSigned) {
    throw const ContractException(tenantMustSignFirstMessage);
  }
  if (contract.isLandlordSigned) {
    throw const ContractException(alreadySignedMessage);
  }
}

// -----------------------------------------------------------------------------
// İtiraz (kiracı, kira sözleşmesi ve tahliye taahhütnamesi için ortak)
// -----------------------------------------------------------------------------

const int minObjectionLength = 10;
const int maxObjectionLength = 500;

const String onlyTenantCanObjectMessage =
    'Bu sözleşmeye yalnızca kiracı itiraz edebilir.';
const String tenantSignedCannotObjectMessage =
    'Sözleşmeyi imzaladığınız için artık itiraz edemezsiniz.';

/// İtiraz notunu doğrular; geçersizse Türkçe mesaj, geçerliyse `null`.
/// Form alanı ve depo aynı kuralı kullanır.
String? validateObjection(String? text) {
  final String value = text?.trim() ?? '';
  if (value.length < minObjectionLength) {
    return 'Lütfen neye itiraz ettiğinizi en az $minObjectionLength '
        'karakterle yazın.';
  }
  if (value.length > maxObjectionLength) {
    return 'İtiraz notu en fazla $maxObjectionLength karakter olabilir.';
  }
  return null;
}

/// Kiracı bu sözleşmeye itiraz edebilir mi? İmzalamadan önce, yalnızca
/// kiracıya gönderilmiş (`pending`) sözleşmede.
void checkCanObjectToContract(
  Contract contract, {
  required String userId,
  required String userEmail,
  required String objection,
}) {
  if (contract.status != ContractStatus.pending) {
    throw const ContractException(contractNotOpenForSigningMessage);
  }
  if (userId == contract.landlordId ||
      Contract.normalizeEmail(userEmail) != contract.tenantEmail) {
    throw const ContractException(onlyTenantCanObjectMessage);
  }
  if (contract.isTenantSigned) {
    throw const ContractException(tenantSignedCannotObjectMessage);
  }
  final String? error = validateObjection(objection);
  if (error != null) throw ContractException(error);
}

const String notExpiredYetMessage = 'Sözleşmenin bitiş tarihi henüz gelmedi.';
const String onlyPartiesCanExpireMessage =
    'Sözleşmeyi yalnızca tarafları güncelleyebilir.';

/// Sözleşme `expired` yapılabilir mi? Aktif olmalı, bitiş günü gelmiş
/// olmalı ve işlemi taraflardan biri yapmalı. [now] testlerde verilir.
void checkCanExpire(
  Contract contract, {
  required String userId,
  DateTime? now,
}) {
  if (userId != contract.landlordId && userId != contract.tenantId) {
    throw const ContractException(onlyPartiesCanExpireMessage);
  }
  if (contract.status != ContractStatus.active) {
    throw const ContractException(activeContractLockedMessage);
  }
  final DateTime today = now ?? DateTime.now();
  final DateTime end = DateTime(
    contract.endDate.year,
    contract.endDate.month,
    contract.endDate.day,
  );
  if (DateTime(today.year, today.month, today.day).isBefore(end)) {
    throw const ContractException(notExpiredYetMessage);
  }
}

/// Ev sahibi sözleşmeyi taslağa geri çekebilir mi?
void checkCanWithdraw(Contract contract, {required String userId}) {
  if (userId != contract.landlordId) {
    throw const ContractException(onlyLandlordCanWithdrawMessage);
  }
  if (contract.status != ContractStatus.pending) {
    throw const ContractException(onlyPendingCanBeWithdrawnMessage);
  }
  if (contract.isTenantSigned) {
    throw const ContractException(tenantSignedCannotWithdrawMessage);
  }
}
