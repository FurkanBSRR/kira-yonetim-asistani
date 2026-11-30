import 'dart:async';

import '../../../core/constants/mock_data.dart';
import '../../auth/domain/app_user.dart';
import '../domain/contract.dart';
import '../domain/eviction_commitment.dart';
import 'contract_repository.dart';
import 'eviction_repository.dart';

/// [MockData.evictionCommitments] ile başlayan, bellekte çalışan sahte
/// tahliye taahhütnamesi deposu.
class MockEvictionRepository implements EvictionRepository {
  MockEvictionRepository({
    this.delay = const Duration(milliseconds: 600),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    for (final Map<String, dynamic> map in MockData.evictionCommitments) {
      final EvictionCommitment commitment = EvictionCommitment.fromMap(map);
      _commitments[commitment.contractId] = commitment;
    }
  }

  /// Ağ gecikmesini taklit eder. Testlerde `Duration.zero` verilir.
  final Duration delay;

  /// "Şimdi"yi belirler; testlerde sabit bir tarih verilir.
  final DateTime Function() _clock;

  final Map<String, EvictionCommitment> _commitments = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  Stream<EvictionCommitment?> watchCommitment(String contractId) {
    late final StreamController<EvictionCommitment?> controller;
    StreamSubscription<void>? subscription;

    controller = StreamController<EvictionCommitment?>(
      onListen: () {
        controller.add(_commitments[contractId]);
        subscription = _changes.stream.listen(
          (_) => controller.add(_commitments[contractId]),
          onDone: controller.close,
        );
      },
      onCancel: () => subscription?.cancel(),
    );

    return controller.stream;
  }

  @override
  Future<EvictionCommitment> requestCommitment({
    required Contract contract,
    required AppUser landlord,
    required DateTime evictionDate,
    required String landlordSignUrl,
  }) async {
    await Future<void>.delayed(delay);
    final DateTime now = _clock();
    final EvictionCommitment? existing = _commitments[contract.id];
    checkCanRequestEviction(
      contract,
      existing: existing,
      userId: landlord.id,
      evictionDate: evictionDate,
      now: now,
    );

    // İptal edilen talebin yerine tamamen yeni bir talep açılır; itiraz
    // edilen talep ise yeni tarihle ve ev sahibinin yeni imzasıyla yeniden
    // gönderilir (itiraz notu temizlenir). Kiracı imzası her iki durumda da
    // boştur: kiracı yalnızca bekleyen talebi imzalayabilir.
    final EvictionCommitment saved = EvictionCommitment(
      contractId: contract.id,
      status: EvictionStatus.requested,
      evictionDate: dateOnly(evictionDate),
      requestedAt: now,
      landlordSignUrl: landlordSignUrl,
      landlordSignedAt: now,
      createdAt: existing == null || existing.status == EvictionStatus.cancelled
          ? now
          : existing.createdAt,
    );
    return _save(saved);
  }

  @override
  Future<EvictionCommitment> signCommitment({
    required Contract contract,
    required AppUser tenant,
    required String tenantSignUrl,
  }) async {
    await Future<void>.delayed(delay);
    final EvictionCommitment? existing = _commitments[contract.id];
    checkCanRespondToEviction(contract, existing: existing, userId: tenant.id);

    return _save(
      existing!.copyWith(
        status: EvictionStatus.signed,
        commitmentDate: _clock(),
        tenantSignUrl: tenantSignUrl,
      ),
    );
  }

  @override
  Future<EvictionCommitment> objectToCommitment({
    required Contract contract,
    required AppUser tenant,
    required String objection,
  }) async {
    await Future<void>.delayed(delay);
    final EvictionCommitment? existing = _commitments[contract.id];
    checkCanRespondToEviction(contract, existing: existing, userId: tenant.id);
    final String? error = validateObjection(objection);
    if (error != null) throw ContractException(error);

    return _save(
      existing!.copyWith(
        status: EvictionStatus.objected,
        objection: objection.trim(),
        objectedAt: _clock(),
      ),
    );
  }

  @override
  Future<EvictionCommitment> cancelRequest({
    required Contract contract,
    required AppUser landlord,
  }) async {
    await Future<void>.delayed(delay);
    final EvictionCommitment? existing = _commitments[contract.id];
    checkCanCancelEviction(contract, existing: existing, userId: landlord.id);

    return _save(existing!.copyWith(status: EvictionStatus.cancelled));
  }

  EvictionCommitment _save(EvictionCommitment commitment) {
    _commitments[commitment.contractId] = commitment;
    if (!_changes.isClosed) _changes.add(null);
    return commitment;
  }

  /// Provider kapatıldığında akışı serbest bırakır.
  void dispose() {
    _changes.close();
  }
}
