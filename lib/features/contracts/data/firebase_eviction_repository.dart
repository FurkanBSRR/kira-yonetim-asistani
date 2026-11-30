import '../../auth/domain/app_user.dart';
import '../domain/contract.dart';
import '../domain/eviction_commitment.dart';
import 'contract_repository.dart';
import 'eviction_repository.dart';

/// `eviction_commitments` koleksiyonuyla çalışacak Firestore deposu.
///
/// Faz 2'nin Firebase adımında yazılacak (güvenlik kuralları ve REST
/// testleriyle birlikte). O zamana kadar taahhüt yok görünür ve işlemler
/// anlaşılır bir hata verir; mock akış `--dart-define=USE_MOCK=true` ile
/// denenebilir.
class FirebaseEvictionRepository implements EvictionRepository {
  static const ContractException _notAvailableYet = ContractException(
    'Bu özellik henüz etkin değil.',
  );

  @override
  Stream<EvictionCommitment?> watchCommitment(String contractId) =>
      Stream.value(null);

  @override
  Future<EvictionCommitment> requestCommitment({
    required Contract contract,
    required AppUser landlord,
    required DateTime evictionDate,
    required String landlordSignUrl,
  }) async => throw _notAvailableYet;

  @override
  Future<EvictionCommitment> signCommitment({
    required Contract contract,
    required AppUser tenant,
    required String tenantSignUrl,
  }) async => throw _notAvailableYet;

  @override
  Future<EvictionCommitment> objectToCommitment({
    required Contract contract,
    required AppUser tenant,
    required String objection,
  }) async => throw _notAvailableYet;

  @override
  Future<EvictionCommitment> cancelRequest({
    required Contract contract,
    required AppUser landlord,
  }) async => throw _notAvailableYet;
}
