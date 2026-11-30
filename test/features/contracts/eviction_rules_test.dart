import 'package:flutter_test/flutter_test.dart';

import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/features/contracts/data/contract_repository.dart';
import 'package:rental_contract_app/features/contracts/data/eviction_repository.dart';
import 'package:rental_contract_app/features/contracts/data/mock_eviction_repository.dart';
import 'package:rental_contract_app/features/contracts/domain/contract.dart';
import 'package:rental_contract_app/features/contracts/domain/eviction_commitment.dart';

import '../../helpers/mock_users.dart';

/// Mock verideki sözleşme. `contract_001`: Ahmet → Mehmet, aktif, kira
/// 01.03.2026'da başladı (ev sahibi 21.02.2026'da imzaladı) → talep en erken
/// 31.03.2026'da açılabilir.
Contract mockContract(String id) {
  final Map<String, dynamic> map = MockData.contracts.firstWhere(
    (c) => c['id'] == id,
  );
  return Contract.fromMap(id, map);
}

Matcher throwsContractMessage(Object message) => throwsA(
  isA<ContractException>().having((e) => e.message, 'message', message),
);

EvictionCommitment commitmentWith(EvictionStatus status) => EvictionCommitment(
  contractId: 'contract_001',
  status: status,
  evictionDate: DateTime(2027, 3, 1),
  requestedAt: DateTime(2026, 11, 1),
  createdAt: DateTime(2026, 11, 1),
);

/// Ev sahibinin talep imzası (testte örnek PNG).
const String landlordSign = MockData.sampleTenantSignatureDataUrl;

void main() {
  final DateTime now = DateTime(2026, 11, 30, 15, 0);
  final Contract active = mockContract('contract_001');
  final String landlordId = MockData.landlordAhmetId;
  final String tenantId = MockData.tenantMehmetId;

  group('30 günlük bekleme süresi', () {
    test('kira başlangıcından 30 gün sonra açılır', () {
      expect(evictionAvailableFrom(active), DateTime(2026, 3, 31));
      expect(
        isEvictionWindowOpen(active, now: DateTime(2026, 3, 30, 23, 59)),
        isFalse,
      );
      expect(isEvictionWindowOpen(active, now: DateTime(2026, 3, 31)), isTrue);
    });

    test('sözleşme başlangıçtan sonra aktif olduysa o günden sayılır', () {
      // contract_002: başlangıç 01.01.2026, ev sahibi 16.12.2025'te imzaladı
      // → başlangıç daha geç, 31.01.2026.
      expect(
        evictionAvailableFrom(mockContract('contract_002')),
        DateTime(2026, 1, 31),
      );
      final Contract lateActivation = active.copyWith(
        landlordSignedAt: DateTime(2026, 4, 10, 18, 0),
      );
      expect(evictionAvailableFrom(lateActivation), DateTime(2026, 5, 10));
    });
  });

  group('checkCanRequestEviction (ev sahibi)', () {
    void check({
      Contract? contract,
      EvictionCommitment? existing,
      String? userId,
      DateTime? evictionDate,
      DateTime? at,
    }) {
      checkCanRequestEviction(
        contract ?? active,
        existing: existing,
        userId: userId ?? landlordId,
        evictionDate: evictionDate ?? DateTime(2027, 3, 1),
        now: at ?? now,
      );
    }

    test('süre dolduktan sonra talep açılır; itiraz/iptalde yeniden', () {
      expect(() => check(), returnsNormally);
      expect(
        () => check(existing: commitmentWith(EvictionStatus.objected)),
        returnsNormally,
      );
      expect(
        () => check(existing: commitmentWith(EvictionStatus.cancelled)),
        returnsNormally,
      );
    });

    test('30 gün dolmadan talep açılamaz', () {
      expect(
        () => check(at: DateTime(2026, 3, 20)),
        throwsContractMessage(
          'Tahliye taahhütnamesi 31.03.2026 tarihinden itibaren '
          'gönderilebilir (kiracının taşınmasından 30 gün sonra).',
        ),
      );
    });

    test('yalnızca ev sahibi, yalnızca aktif sözleşmede', () {
      expect(
        () => check(userId: tenantId),
        throwsContractMessage(evictionOnlyLandlordMessage),
      );
      for (final String id in [
        'contract_003',
        'contract_004',
        'contract_005',
      ]) {
        expect(
          () => check(contract: mockContract(id)),
          throwsContractMessage(evictionOnlyActiveMessage),
          reason: id,
        );
      }
    });

    test('bekleyen veya imzalanmış talep varken yenisi açılamaz', () {
      expect(
        () => check(existing: commitmentWith(EvictionStatus.requested)),
        throwsContractMessage(evictionAwaitingTenantMessage),
      );
      expect(
        () => check(existing: commitmentWith(EvictionStatus.signed)),
        throwsContractMessage(evictionAlreadySignedMessage),
      );
    });

    test('tahliye tarihi bugünden sonra olmalı', () {
      expect(
        () => check(evictionDate: DateTime(2026, 11, 30, 23, 0)),
        throwsContractMessage(evictionDateInPastMessage),
      );
    });
  });

  group('checkCanRespondToEviction / checkCanCancelEviction', () {
    test('yalnızca kiracı, yalnızca bekleyen talebe yanıt verir', () {
      expect(
        () => checkCanRespondToEviction(
          active,
          existing: commitmentWith(EvictionStatus.requested),
          userId: tenantId,
        ),
        returnsNormally,
      );
      expect(
        () => checkCanRespondToEviction(
          active,
          existing: commitmentWith(EvictionStatus.requested),
          userId: landlordId,
        ),
        throwsContractMessage(evictionOnlyTenantMessage),
      );
      for (final EvictionStatus status in [
        EvictionStatus.objected,
        EvictionStatus.cancelled,
      ]) {
        expect(
          () => checkCanRespondToEviction(
            active,
            existing: commitmentWith(status),
            userId: tenantId,
          ),
          throwsContractMessage(evictionNotRequestedMessage),
        );
      }
      expect(
        () =>
            checkCanRespondToEviction(active, existing: null, userId: tenantId),
        throwsContractMessage(evictionNotRequestedMessage),
      );
    });

    test('imzalanmış taahhüt iptal edilemez', () {
      expect(
        () => checkCanCancelEviction(
          active,
          existing: commitmentWith(EvictionStatus.signed),
          userId: landlordId,
        ),
        throwsContractMessage(evictionAlreadySignedMessage),
      );
      expect(
        () => checkCanCancelEviction(
          active,
          existing: commitmentWith(EvictionStatus.objected),
          userId: landlordId,
        ),
        returnsNormally,
      );
    });
  });

  group('MockEvictionRepository: talep → itiraz → yeniden → imza', () {
    late MockEvictionRepository repository;

    setUp(() {
      repository = MockEvictionRepository(
        delay: Duration.zero,
        clock: () => now,
      );
    });
    tearDown(() => repository.dispose());

    test('mock veride contract_002 imzalı, contract_001 talepsiz', () async {
      final EvictionCommitment? signed = await repository
          .watchCommitment('contract_002')
          .first;
      expect(signed?.status, EvictionStatus.signed);
      expect(await repository.watchCommitment('contract_001').first, isNull);
    });

    test('tam akış', () async {
      final expectation = expectLater(
        repository.watchCommitment('contract_001').map((c) => c?.status),
        emitsInOrder([
          null,
          EvictionStatus.requested,
          EvictionStatus.objected,
          EvictionStatus.requested,
          EvictionStatus.signed,
        ]),
      );

      final requested = await repository.requestCommitment(
        contract: active,
        landlord: mockUser(landlordId),
        evictionDate: DateTime(2027, 1, 15, 10),
        landlordSignUrl: landlordSign,
      );
      expect(requested.evictionDate, DateTime(2027, 1, 15));
      expect(requested.commitmentDate, isNull);
      // Önce ev sahibi imzalar; kiracı imzası boş başlar.
      expect(requested.landlordSignUrl, landlordSign);
      expect(requested.landlordSignedAt, now);
      expect(requested.tenantSignUrl, isNull);

      // Kiracı kısa notla itiraz edemez.
      await expectLater(
        repository.objectToCommitment(
          contract: active,
          tenant: mockUser(tenantId),
          objection: 'Olmaz',
        ),
        throwsA(isA<ContractException>()),
      );
      final objected = await repository.objectToCommitment(
        contract: active,
        tenant: mockUser(tenantId),
        objection: '  Sözleşme bitişi 01.03.2027, tarih erken.  ',
      );
      expect(objected.objection, 'Sözleşme bitişi 01.03.2027, tarih erken.');

      final resent = await repository.requestCommitment(
        contract: active,
        landlord: mockUser(landlordId),
        evictionDate: DateTime(2027, 3, 1),
        landlordSignUrl: landlordSign,
      );
      expect(resent.objection, isNull);
      expect(resent.evictionDate, DateTime(2027, 3, 1));
      // Düzenlenen sürüm ev sahibinin yeni imzasıyla gönderilir.
      expect(resent.landlordSignUrl, landlordSign);
      expect(resent.tenantSignUrl, isNull);
      expect(resent.createdAt, requested.createdAt);

      final signed = await repository.signCommitment(
        contract: active,
        tenant: mockUser(tenantId),
        tenantSignUrl: MockData.sampleTenantSignatureDataUrl,
      );
      expect(signed.commitmentDate, now);
      await expectation;

      // İmzadan sonra iptal ve yeni talep yok.
      await expectLater(
        repository.cancelRequest(
          contract: active,
          landlord: mockUser(landlordId),
        ),
        throwsContractMessage(evictionAlreadySignedMessage),
      );
    });

    test('iptal edilen talebin yerine yenisi açılır', () async {
      await repository.requestCommitment(
        contract: active,
        landlord: mockUser(landlordId),
        evictionDate: DateTime(2027, 3, 1),
        landlordSignUrl: landlordSign,
      );
      final cancelled = await repository.cancelRequest(
        contract: active,
        landlord: mockUser(landlordId),
      );
      expect(cancelled.status, EvictionStatus.cancelled);
      await expectLater(
        repository.signCommitment(
          contract: active,
          tenant: mockUser(tenantId),
          tenantSignUrl: MockData.sampleTenantSignatureDataUrl,
        ),
        throwsContractMessage(evictionNotRequestedMessage),
      );
      final again = await repository.requestCommitment(
        contract: active,
        landlord: mockUser(landlordId),
        evictionDate: DateTime(2027, 6, 1),
        landlordSignUrl: landlordSign,
      );
      expect(again.status, EvictionStatus.requested);
    });
  });

  test('itiraz notu 10-500 karakter olmalı', () {
    expect(validateObjection('kısa'), isNotNull);
    expect(validateObjection('          '), isNotNull);
    expect(validateObjection('Depozito çok yüksek.'), isNull);
    expect(validateObjection('a' * 501), isNotNull);
  });

  test('taahhüt metni adres, tarih ve ev sahibi adını içerir', () {
    final String text = EvictionCommitment.statement(
      propertyAddress: 'Moda Cad. No:5 Kadıköy/İstanbul',
      evictionDate: DateTime(2027, 3, 1),
      landlordName: 'Ahmet Yılmaz',
    );
    expect(text, contains('Moda Cad. No:5 Kadıköy/İstanbul'));
    expect(text, contains('01.03.2027'));
    expect(text, contains('Ahmet Yılmaz adlı ev sahibine'));
  });
}
