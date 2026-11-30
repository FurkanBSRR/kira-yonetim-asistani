import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/services/signature_store.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/contract_repository.dart';
import '../data/eviction_repository.dart';
import '../data/firebase_eviction_repository.dart';
import '../data/mock_eviction_repository.dart';
import '../domain/contract.dart';
import '../domain/eviction_commitment.dart';
import 'contract_providers.dart';

/// Tahliye taahhütnamesi deposu: varsayılan Firestore,
/// `--dart-define=USE_MOCK=true` ile sahte depo. Testlerde
/// `MockEvictionRepository` ile değiştirilir.
final evictionRepositoryProvider = Provider<EvictionRepository>((ref) {
  if (ref.watch(appUseMockProvider)) {
    final MockEvictionRepository repository = MockEvictionRepository();
    ref.onDispose(repository.dispose);
    return repository;
  }
  return FirebaseEvictionRepository();
});

/// Sözleşmenin tahliye taahhütnamesi (yoksa `null`), canlı.
final evictionCommitmentProvider = StreamProvider.autoDispose
    .family<EvictionCommitment?, String>((ref, contractId) {
      return ref.watch(evictionRepositoryProvider).watchCommitment(contractId);
    });

/// Taahhütname işlemlerinin (talep, imza, itiraz, iptal) yükleniyor
/// durumu. Hatalar çağırana fırlatılır; ekran Türkçe SnackBar gösterir.
final evictionActionsProvider =
    AsyncNotifierProvider.autoDispose<EvictionActionsController, void>(
      EvictionActionsController.new,
    );

class EvictionActionsController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  EvictionRepository get _repository => ref.read(evictionRepositoryProvider);

  AppUser _currentUser() {
    final AppUser? user = ref.read(authStateChangesProvider).value;
    if (user == null) {
      throw const ContractException(
        'Oturum bulunamadı. Lütfen tekrar giriş yapın.',
      );
    }
    return user;
  }

  /// Ev sahibi: imzalayıp talep açar veya itiraz edilen talebi yeniden
  /// imzalayarak gönderir. Kurallar imza kaydedilmeden önce kontrol edilir.
  Future<EvictionCommitment> request({
    required Contract contract,
    required EvictionCommitment? existing,
    required DateTime evictionDate,
    required Uint8List pngBytes,
  }) {
    return _run(() async {
      final AppUser user = _currentUser();
      checkCanRequestEviction(
        contract,
        existing: existing,
        userId: user.id,
        evictionDate: evictionDate,
      );
      final String signUrl = await ref
          .read(signatureStoreProvider)
          .saveSignature(
            contractId: contract.id,
            signer: SignatureSigner.landlord,
            pngBytes: pngBytes,
          );
      return _repository.requestCommitment(
        contract: contract,
        landlord: user,
        evictionDate: evictionDate,
        landlordSignUrl: signUrl,
      );
    });
  }

  /// Kiracı: kuralları kontrol eder, imzayı [SignatureStore]'a kaydeder ve
  /// taahhüdü imzalar. Kurallar imza kaydedilmeden önce de kontrol edilir;
  /// böylece geçersiz bir işlemde boşuna imza kaydedilmez.
  Future<EvictionCommitment> sign({
    required Contract contract,
    required EvictionCommitment? existing,
    required Uint8List pngBytes,
  }) {
    return _run(() async {
      final AppUser user = _currentUser();
      checkCanRespondToEviction(contract, existing: existing, userId: user.id);
      final String signUrl = await ref
          .read(signatureStoreProvider)
          .saveSignature(
            contractId: contract.id,
            signer: SignatureSigner.tenant,
            pngBytes: pngBytes,
          );
      return _repository.signCommitment(
        contract: contract,
        tenant: user,
        tenantSignUrl: signUrl,
      );
    });
  }

  /// Kiracı: talebe itiraz eder; not ev sahibine iletilir.
  Future<EvictionCommitment> object({
    required Contract contract,
    required String objection,
  }) {
    return _run(
      () => _repository.objectToCommitment(
        contract: contract,
        tenant: _currentUser(),
        objection: objection,
      ),
    );
  }

  /// Ev sahibi: imzalanmamış talebi iptal eder.
  Future<EvictionCommitment> cancel(Contract contract) {
    return _run(
      () => _repository.cancelRequest(
        contract: contract,
        landlord: _currentUser(),
      ),
    );
  }

  Future<EvictionCommitment> _run(
    Future<EvictionCommitment> Function() action,
  ) async {
    state = const AsyncLoading();
    try {
      final EvictionCommitment result = await action();
      if (ref.mounted) state = const AsyncData(null);
      return result;
    } catch (error, stackTrace) {
      if (ref.mounted) state = AsyncError(error, stackTrace);
      rethrow;
    }
  }
}
