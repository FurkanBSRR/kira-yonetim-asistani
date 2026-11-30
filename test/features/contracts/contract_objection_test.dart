import 'package:flutter_test/flutter_test.dart';

import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/features/contracts/data/contract_repository.dart';
import 'package:rental_contract_app/features/contracts/data/mock_contract_repository.dart';
import 'package:rental_contract_app/features/contracts/domain/contract.dart';

import '../../helpers/mock_users.dart';

Matcher throwsContractMessage(Object message) => throwsA(
  isA<ContractException>().having((e) => e.message, 'message', message),
);

void main() {
  late MockContractRepository repository;

  setUp(() => repository = MockContractRepository(delay: Duration.zero));
  tearDown(() => repository.dispose());

  // contract_003: Ahmet → Emre, imza bekliyor, kiracı henüz imzalamadı.
  const String contractId = 'contract_003';
  final emre = mockUser(MockData.tenantEmreId);

  test('kiracı itiraz eder: sözleşme taslağa döner, not kaydedilir', () async {
    final Contract draft = await repository.objectToContract(
      contractId: contractId,
      tenant: emre,
      objection: '  Kira bedeli konuştuğumuzdan yüksek.  ',
    );
    expect(draft.status, ContractStatus.draft);
    expect(draft.tenantObjection, 'Kira bedeli konuştuğumuzdan yüksek.');
    expect(draft.objectedAt, isNotNull);
    expect(draft.hasObjection, isTrue);

    // Taslak kiracının listesinde görünmez.
    final List<Contract> tenantList = await repository
        .watchTenantContracts(emre.email)
        .first;
    expect(tenantList.map((c) => c.id), isNot(contains(contractId)));

    // Taslağa dönmüş sözleşmeye tekrar itiraz edilemez.
    await expectLater(
      repository.objectToContract(
        contractId: contractId,
        tenant: emre,
        objection: 'Bir itiraz daha yazıyorum.',
      ),
      throwsContractMessage(contractNotOpenForSigningMessage),
    );
  });

  test('ev sahibi veya başka kiracı itiraz edemez', () async {
    await expectLater(
      repository.objectToContract(
        contractId: contractId,
        tenant: mockUser(MockData.landlordAhmetId),
        objection: 'Ev sahibi kendi sözleşmesine itiraz ediyor.',
      ),
      throwsContractMessage(onlyTenantCanObjectMessage),
    );
    await expectLater(
      repository.objectToContract(
        contractId: contractId,
        tenant: mockUser(MockData.tenantMehmetId),
        objection: 'Başka bir kiracı itiraz ediyor.',
      ),
      throwsContractMessage(onlyTenantCanObjectMessage),
    );
  });

  test('imzaladıktan sonra itiraz edilemez', () async {
    // contract_006: Mehmet imzalamış, ev sahibi imzası bekleniyor.
    await expectLater(
      repository.objectToContract(
        contractId: 'contract_006',
        tenant: mockUser(MockData.tenantMehmetId),
        objection: 'İmzaladıktan sonra fikrim değişti.',
      ),
      throwsContractMessage(tenantSignedCannotObjectMessage),
    );
  });

  test('not 10 karakterden kısa olamaz', () async {
    await expectLater(
      repository.objectToContract(
        contractId: contractId,
        tenant: emre,
        objection: 'Hayır',
      ),
      throwsA(isA<ContractException>()),
    );
  });

  test('copyWith(clearObjection) notu temizler', () {
    final Contract contract = Contract.fromMap(
      contractId,
      MockData.contracts.firstWhere((c) => c['id'] == contractId),
    ).copyWith(tenantObjection: 'Not', objectedAt: DateTime(2026, 11, 30));
    final Contract cleared = contract.copyWith(clearObjection: true);
    expect(cleared.tenantObjection, isNull);
    expect(cleared.objectedAt, isNull);
  });
}
