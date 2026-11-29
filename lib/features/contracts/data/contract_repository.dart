import '../../../core/utils/validators.dart';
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
  Future<Contract> createContract(Contract contract);

  /// Var olan sözleşmeyi günceller (taslak düzenleme, Faz 2'de imza ve
  /// durum değişiklikleri). Yalnızca taslaklar düzenlenebilir: kiracıya
  /// gönderilmiş, aktif veya süresi dolmuş sözleşmeler kilitlidir
  /// (bkz. [checkContractEditable]).
  Future<Contract> updateContract(Contract contract);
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
