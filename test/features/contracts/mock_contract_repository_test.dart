import 'package:flutter_test/flutter_test.dart';
import 'package:rental_contract_app/core/utils/validators.dart';
import 'package:rental_contract_app/features/contracts/data/contract_repository.dart';
import 'package:rental_contract_app/features/contracts/data/mock_contract_repository.dart';
import 'package:rental_contract_app/features/contracts/domain/contract.dart';

import '../../helpers/mock_users.dart';
import 'contract_model_test.dart' show sampleContract;

void main() {
  late MockContractRepository repository;

  setUp(() => repository = MockContractRepository(delay: Duration.zero));
  tearDown(() => repository.dispose());

  List<String> ids(List<Contract> contracts) =>
      contracts.map((c) => c.id).toList();

  test(
    'ev sahibi taslaklar dahil tüm sözleşmelerini en yeni önce görür',
    () async {
      final contracts = await repository
          .watchLandlordContracts('user_landlord_001')
          .first;
      expect(ids(contracts), [
        'contract_004',
        'contract_006',
        'contract_003',
        'contract_001',
      ]);
    },
  );

  test('kiracı e-postasıyla eşleşen sözleşmeleri görür (büyük/küçük harf duyarsız)', () async {
    final contracts = await repository
        .watchTenantContracts('  MEHMET.Demir@example.com ')
        .first;
    expect(ids(contracts), ['contract_006', 'contract_001', 'contract_005']);
  });

  test('kiracı taslakları görmez; taslak pending olunca görür', () async {
    const email = 'kiraci.adayi@example.com'; // contract_004 (draft)
    expect(await repository.watchTenantContracts(email).first, isEmpty);

    final draft =
        (await repository.watchLandlordContracts('user_landlord_001').first)
            .firstWhere((c) => c.id == 'contract_004');
    expect(draft.status, ContractStatus.draft);

    await repository.updateContract(
      draft.copyWith(status: ContractStatus.pending),
      landlord: mockUser('user_landlord_001'),
    );

    final visible = await repository.watchTenantContracts(email).first;
    expect(ids(visible), ['contract_004']);
    expect(visible.single.status, ContractStatus.pending);
  });

  test('kiracı listesinde hiçbir zaman draft durumu bulunmaz', () async {
    for (final email in [
      'mehmet.demir@example.com',
      'zeynep.sahin@example.com',
      'emre.ozturk@example.com',
      'kiraci.adayi@example.com',
    ]) {
      final contracts = await repository.watchTenantContracts(email).first;
      expect(
        contracts.where((c) => c.status == ContractStatus.draft),
        isEmpty,
        reason: email,
      );
    }
  });

  test('yeni sözleşme kimlik alır ve listeye anında düşer', () async {
    final expectation = expectLater(
      repository
          .watchLandlordContracts('user_landlord_001')
          .map((list) => list.length),
      emitsInOrder([4, 5]),
    );

    final saved = await repository.createContract(
      sampleContract(tenantEmail: ' Yeni.Kiraci@Example.com '),
      landlord: mockUser('user_landlord_001'),
    );
    await expectation;

    expect(saved.id, startsWith('contract_'));
    expect(saved.tenantEmail, 'yeni.kiraci@example.com');
  });

  test('bulunamayan sözleşme güncellenemez', () async {
    await expectLater(
      repository.updateContract(
        sampleContract().copyWith(id: 'yok'),
        landlord: mockUser('user_landlord_001'),
      ),
      throwsA(isA<ContractException>()),
    );
  });

  test('aktif sözleşme kilitlidir, güncellenemez', () async {
    final active =
        (await repository.watchLandlordContracts('user_landlord_001').first)
            .firstWhere((c) => c.id == 'contract_001');
    await expectLater(
      repository.updateContract(
        active.copyWith(status: ContractStatus.draft),
        landlord: mockUser('user_landlord_001'),
      ),
      throwsA(
        isA<ContractException>().having(
          (e) => e.message,
          'message',
          activeContractLockedMessage,
        ),
      ),
    );
  });

  test(
    'kiracıya gönderilmiş (pending) sözleşme kilitlidir, güncellenemez',
    () async {
      final pending =
          (await repository.watchLandlordContracts('user_landlord_001').first)
              .firstWhere((c) => c.id == 'contract_003');
      expect(pending.status, ContractStatus.pending);

      await expectLater(
        repository.updateContract(
          pending.copyWith(status: ContractStatus.draft),
          landlord: mockUser('user_landlord_001'),
        ),
        throwsA(
          isA<ContractException>().having(
            (e) => e.message,
            'message',
            'Bu sözleşme kiracıya gönderildiği için düzenlenemez.',
          ),
        ),
      );

      // Reddedilen güncelleme kaydı değiştirmemiş olmalı.
      final after =
          (await repository.watchLandlordContracts('user_landlord_001').first)
              .firstWhere((c) => c.id == 'contract_003');
      expect(after.status, ContractStatus.pending);
    },
  );

  group('checkContractEditable (mock ve Firebase deposunun ortak kilidi)', () {
    test('taslak düzenlenebilir', () {
      expect(
        () => checkContractEditable(ContractStatus.draft),
        returnsNormally,
      );
    });

    test('pending için kiracıya gönderildi mesajı', () {
      expect(
        () => checkContractEditable(ContractStatus.pending),
        throwsA(
          isA<ContractException>().having(
            (e) => e.message,
            'message',
            pendingContractLockedMessage,
          ),
        ),
      );
    });

    for (final status in [ContractStatus.active, ContractStatus.expired]) {
      test('${status.value} için kilitli mesajı', () {
        expect(
          () => checkContractEditable(status),
          throwsA(
            isA<ContractException>().having(
              (e) => e.message,
              'message',
              activeContractLockedMessage,
            ),
          ),
        );
      });
    }
  });

  test('depozito sınırı veri katmanında da uygulanır', () async {
    final contract = sampleContract(monthlyRent: 10000);
    final overLimit = Contract.fromMap('', {
      ...contract.toMap(),
      'depositAmount': 30001.0,
    });
    await expectLater(
      repository.createContract(
        overLimit,
        landlord: mockUser('user_landlord_001'),
      ),
      throwsA(
        isA<ContractException>().having(
          (e) => e.message,
          'message',
          Validators.depositLimitMessage,
        ),
      ),
    );
  });
}
