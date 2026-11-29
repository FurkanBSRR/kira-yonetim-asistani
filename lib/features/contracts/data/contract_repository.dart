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
  /// durum değişiklikleri). Aktif veya süresi dolmuş sözleşmeler kilitlidir.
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
