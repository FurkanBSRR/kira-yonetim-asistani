import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/notification_service.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/contract_repository.dart';
import '../domain/contract.dart';
import '../domain/contract_reminders.dart';
import 'contract_providers.dart';

/// Yerel bildirimler: Android/iOS'ta gerçek bildirim, web'de (Chrome) ve
/// testlerde hiçbir şey yapmayan uygulama.
final reminderNotifierProvider = Provider<ReminderNotifier>((ref) {
  return LocalReminderNotifier.isSupported
      ? LocalReminderNotifier()
      : const NoopReminderNotifier();
});

/// Kullanıcının taraf olduğu tüm sözleşmeler (ev sahibi ve kiracı rolleri
/// birlikte; ana ekrandaki görünümden bağımsız).
final allUserContractsProvider = StreamProvider<List<Contract>>((ref) {
  final AppUser? user = ref.watch(
    authStateChangesProvider.select((auth) => auth.value),
  );
  if (user == null) return Stream.value(const <Contract>[]);
  final ContractRepository repository = ref.watch(contractRepositoryProvider);

  final List<Stream<List<Contract>>> sources = [
    if (user.isLandlord) repository.watchLandlordContracts(user.id),
    if (user.isTenant) repository.watchTenantContracts(user.email),
  ];
  if (sources.isEmpty) return Stream.value(const <Contract>[]);
  return _combine(sources);
});

/// Akışların son değerlerini birleştirir (aynı sözleşme bir kez).
Stream<List<Contract>> _combine(List<Stream<List<Contract>>> sources) {
  final List<List<Contract>?> latest = List.filled(sources.length, null);
  final List<StreamSubscription<List<Contract>>> subscriptions = [];
  late final StreamController<List<Contract>> controller;

  void emit() {
    if (latest.any((value) => value == null)) return;
    final Map<String, Contract> byId = {
      for (final List<Contract>? list in latest)
        for (final Contract contract in list!) contract.id: contract,
    };
    controller.add(List.unmodifiable(byId.values));
  }

  controller = StreamController<List<Contract>>(
    onListen: () {
      for (int i = 0; i < sources.length; i++) {
        subscriptions.add(
          sources[i].listen((value) {
            latest[i] = value;
            emit();
          }, onError: controller.addError),
        );
      }
    },
    onCancel: () async {
      for (final StreamSubscription<List<Contract>> s in subscriptions) {
        await s.cancel();
      }
    },
  );
  return controller.stream;
}

/// Sözleşmeler her değiştiğinde:
/// 1. Bitiş günü gelmiş aktif sözleşmeleri `expired` yapar (ayrı metot;
///    düzenleme kilidi korunur).
/// 2. Yerel bildirimleri (bitişe 1 ay kala, kiracıya fesih bildirimi
///    hatırlatması, ev sahibine taahhütname zamanı) yeniden planlar.
///
/// Ana ekran bu provider'ı dinleyerek etkinleştirir.
final reminderSyncProvider = Provider<void>((ref) {
  final Set<String> expireAttempted = {};

  ref.listen<AsyncValue<List<Contract>>>(allUserContractsProvider, (
    previous,
    next,
  ) {
    final List<Contract>? contracts = next.value;
    final AppUser? user = ref.read(authStateChangesProvider).value;
    if (contracts == null || user == null) return;
    final DateTime now = DateTime.now();

    for (final Contract contract in contracts) {
      if (shouldExpire(contract, now) && expireAttempted.add(contract.id)) {
        ref
            .read(contractRepositoryProvider)
            .markExpired(contractId: contract.id, userId: user.id)
            .then<void>(
              (_) {},
              onError: (Object error) =>
                  debugPrint('Sözleşme süresi güncellenemedi: $error'),
            );
      }
    }

    ref
        .read(reminderNotifierProvider)
        .sync(
          buildReminders(
            contracts.where((c) => !shouldExpire(c, now)),
            userId: user.id,
            now: now,
          ),
        );
  }, fireImmediately: true);
});
