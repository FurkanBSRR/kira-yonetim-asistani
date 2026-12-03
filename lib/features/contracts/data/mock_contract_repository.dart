import 'dart:async';

import '../../../core/constants/mock_data.dart';
import '../../auth/domain/app_user.dart';
import '../domain/contract.dart';
import 'contract_repository.dart';

/// [MockData.contracts] ile başlayan, bellekte çalışan sahte sözleşme deposu.
class MockContractRepository implements ContractRepository {
  MockContractRepository({this.delay = const Duration(milliseconds: 600)}) {
    for (final Map<String, dynamic> map in MockData.contracts) {
      _contracts.add(Contract.fromMap(map['id'] as String, map));
    }
  }

  /// Ağ gecikmesini taklit eder. Testlerde `Duration.zero` verilir.
  final Duration delay;

  final List<Contract> _contracts = [];
  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// Kiracının görebileceği durumlar (taslaklar hariç).
  static const Set<ContractStatus> tenantVisibleStatuses = {
    ContractStatus.pending,
    ContractStatus.active,
    ContractStatus.expired,
  };

  @override
  Stream<List<Contract>> watchLandlordContracts(String landlordId) {
    return _watch((c) => c.landlordId == landlordId);
  }

  @override
  Stream<List<Contract>> watchTenantContracts(String tenantEmail) {
    final String email = Contract.normalizeEmail(tenantEmail);
    return _watch(
      (c) => c.tenantEmail == email && tenantVisibleStatuses.contains(c.status),
    );
  }

  @override
  Future<Contract> createContract(
    Contract contract, {
    required AppUser landlord,
  }) async {
    await Future<void>.delayed(delay);
    checkContractBusinessRules(contract);

    final Contract saved = withLandlordProfile(
      contract,
      landlord,
    ).copyWith(id: 'contract_${DateTime.now().microsecondsSinceEpoch}');
    _contracts.add(saved);
    _notify();
    return saved;
  }

  @override
  Future<Contract> updateContract(
    Contract contract, {
    required AppUser landlord,
  }) async {
    await Future<void>.delayed(delay);

    final int index = _contracts.indexWhere((c) => c.id == contract.id);
    if (index == -1) {
      throw const ContractException('Güncellenecek sözleşme bulunamadı.');
    }
    checkContractEditable(_contracts[index].status);
    checkContractBusinessRules(contract);

    final Contract saved = withLandlordProfile(contract, landlord);
    _contracts[index] = saved;
    _notify();
    return saved;
  }

  @override
  Future<Contract> signAsTenant({
    required String contractId,
    required AppUser tenant,
    required String signUrl,
  }) async {
    await Future<void>.delayed(delay);
    final int index = _indexOf(contractId);
    checkCanTenantSign(
      _contracts[index],
      userId: tenant.id,
      userEmail: tenant.email,
    );

    final Contract signed = _contracts[index].copyWith(
      tenantId: tenant.id,
      tenantSignUrl: signUrl,
      tenantSignedAt: DateTime.now(),
      tenantName: tenant.fullName,
      tenantTcNo: tenant.tcNo,
      tenantPhone: tenant.phone,
    );
    _contracts[index] = signed;
    _notify();
    return signed;
  }

  @override
  Future<Contract> signAsLandlord({
    required String contractId,
    required String landlordId,
    required String signUrl,
  }) async {
    await Future<void>.delayed(delay);
    final int index = _indexOf(contractId);
    checkCanLandlordSign(_contracts[index], userId: landlordId);

    final Contract signed = _contracts[index].copyWith(
      landlordSignUrl: signUrl,
      landlordSignedAt: DateTime.now(),
      status: ContractStatus.active,
    );
    _contracts[index] = signed;
    _notify();
    return signed;
  }

  @override
  Future<Contract> withdrawToDraft({
    required String contractId,
    required String landlordId,
  }) async {
    await Future<void>.delayed(delay);
    final int index = _indexOf(contractId);
    checkCanWithdraw(_contracts[index], userId: landlordId);

    final Contract draft = _contracts[index].copyWith(
      status: ContractStatus.draft,
    );
    _contracts[index] = draft;
    _notify();
    return draft;
  }

  @override
  Future<Contract> objectToContract({
    required String contractId,
    required AppUser tenant,
    required String objection,
  }) async {
    await Future<void>.delayed(delay);
    final int index = _indexOf(contractId);
    checkCanObjectToContract(
      _contracts[index],
      userId: tenant.id,
      userEmail: tenant.email,
      objection: objection,
    );

    final Contract draft = _contracts[index].copyWith(
      status: ContractStatus.draft,
      tenantObjection: objection.trim(),
      objectedAt: DateTime.now(),
    );
    _contracts[index] = draft;
    _notify();
    return draft;
  }

  @override
  Future<Contract> markExpired({
    required String contractId,
    required String userId,
  }) async {
    await Future<void>.delayed(delay);
    final int index = _indexOf(contractId);
    checkCanExpire(_contracts[index], userId: userId);

    final Contract expired = _contracts[index].copyWith(
      status: ContractStatus.expired,
    );
    _contracts[index] = expired;
    _notify();
    return expired;
  }

  int _indexOf(String contractId) {
    final int index = _contracts.indexWhere((c) => c.id == contractId);
    if (index == -1) {
      throw const ContractException('Sözleşme bulunamadı.');
    }
    return index;
  }

  /// Provider kapatıldığında akışı serbest bırakır.
  void dispose() {
    _changes.close();
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  /// Dinlemeye başlanınca mevcut listeyi, sonra her değişiklikte güncel
  /// listeyi yayınlar (Firestore `snapshots()` davranışı).
  Stream<List<Contract>> _watch(bool Function(Contract) test) {
    List<Contract> snapshot() => List.unmodifiable(
      _contracts.where(test).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
    );

    late final StreamController<List<Contract>> controller;
    StreamSubscription<void>? subscription;

    controller = StreamController<List<Contract>>(
      onListen: () {
        controller.add(snapshot());
        subscription = _changes.stream.listen(
          (_) => controller.add(snapshot()),
          onDone: controller.close,
        );
      },
      onCancel: () => subscription?.cancel(),
    );

    return controller.stream;
  }
}
