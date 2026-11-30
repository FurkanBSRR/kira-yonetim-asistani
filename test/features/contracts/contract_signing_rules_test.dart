import 'package:flutter_test/flutter_test.dart';
import 'package:rental_contract_app/features/contracts/data/contract_repository.dart';
import 'package:rental_contract_app/features/contracts/data/mock_contract_repository.dart';
import 'package:rental_contract_app/features/contracts/domain/contract.dart';

import '../../helpers/mock_users.dart';
import 'contract_model_test.dart' show sampleContract;

const String ahmetId = 'user_landlord_001'; // ev sahibi + kiracı rolü
const String ahmetEmail = 'ahmet.yilmaz@example.com';
const String ayseId = 'user_landlord_002';
const String mehmetId = 'user_tenant_001';
const String mehmetEmail = 'mehmet.demir@example.com';
const String emreId = 'user_tenant_003';
const String emreEmail = 'emre.ozturk@example.com';
const String signUrl = 'data:image/png;base64,iVBORw0KGgo=';

Matcher throwsMessage(String message) => throwsA(
  isA<ContractException>().having((e) => e.message, 'message', message),
);

void main() {
  late MockContractRepository repository;

  setUp(() => repository = MockContractRepository(delay: Duration.zero));
  tearDown(() => repository.dispose());

  Future<Contract> landlordContract(String id, {String owner = ahmetId}) async {
    final contracts = await repository.watchLandlordContracts(owner).first;
    return contracts.firstWhere((c) => c.id == id);
  }

  group('imza sırası: önce kiracı, sonra ev sahibi', () {
    test('kiracı imzalar → pending kalır, tenantId ve tarih yazılır; ev sahibi '
        'imzalar → active ve kilitli', () async {
      final DateTime before = DateTime.now();

      final afterTenant = await repository.signAsTenant(
        contractId: 'contract_003',
        tenant: tenantProfile(emreId, '  EMRE.Ozturk@example.com '),
        signUrl: signUrl,
      );
      expect(afterTenant.status, ContractStatus.pending);
      expect(afterTenant.tenantId, emreId);
      expect(afterTenant.tenantSignUrl, signUrl);
      expect(afterTenant.tenantSignedAt, isNotNull);
      expect(afterTenant.tenantSignedAt!.isBefore(before), isFalse);
      expect(afterTenant.isLandlordSigned, isFalse);

      final afterLandlord = await repository.signAsLandlord(
        contractId: 'contract_003',
        landlordId: ahmetId,
        signUrl: signUrl,
      );
      expect(afterLandlord.status, ContractStatus.active);
      expect(afterLandlord.landlordSignUrl, signUrl);
      expect(afterLandlord.landlordSignedAt, isNotNull);
      expect(afterLandlord.isEditable, isFalse);

      // Akış dinleyicileri de güncel hali görür.
      final listed = await landlordContract('contract_003');
      expect(listed.status, ContractStatus.active);

      await expectLater(
        repository.updateContract(
          listed.copyWith(status: ContractStatus.draft),
          landlord: mockUser(ahmetId),
        ),
        throwsMessage(activeContractLockedMessage),
      );
    });

    test('ev sahibi kiracıdan önce imzalayamaz', () async {
      await expectLater(
        repository.signAsLandlord(
          contractId: 'contract_003',
          landlordId: ahmetId,
          signUrl: signUrl,
        ),
        throwsMessage(tenantMustSignFirstMessage),
      );
      expect((await landlordContract('contract_003')).landlordSignUrl, isNull);
    });

    test('kiracı imzaladıktan sonra hiçbir madde değiştirilemez', () async {
      final signed = await landlordContract('contract_006');
      expect(signed.isTenantSigned, isTrue);

      await expectLater(
        repository.updateContract(signed, landlord: mockUser(ahmetId)),
        throwsMessage(pendingContractLockedMessage),
      );
      await expectLater(
        repository.withdrawToDraft(
          contractId: 'contract_006',
          landlordId: ahmetId,
        ),
        throwsMessage(tenantSignedCannotWithdrawMessage),
      );
    });

    test('ev sahibi contract_006 imzasıyla sözleşmeyi aktif eder', () async {
      final active = await repository.signAsLandlord(
        contractId: 'contract_006',
        landlordId: ahmetId,
        signUrl: signUrl,
      );
      expect(active.status, ContractStatus.active);
      expect(active.tenantSignedAt, DateTime(2026, 11, 29, 18, 20));
    });

    test('aynı taraf iki kez imzalayamaz', () async {
      await expectLater(
        repository.signAsTenant(
          contractId: 'contract_006',
          tenant: tenantProfile(mehmetId, mehmetEmail),
          signUrl: signUrl,
        ),
        throwsMessage(alreadySignedMessage),
      );
    });
  });

  group('yetki', () {
    test('e-postası eşleşmeyen kullanıcı kiracı olarak imzalayamaz', () async {
      await expectLater(
        repository.signAsTenant(
          contractId: 'contract_003',
          tenant: tenantProfile(mehmetId, mehmetEmail),
          signUrl: signUrl,
        ),
        throwsMessage(onlyTenantCanSignMessage),
      );
    });

    test('başka bir ev sahibi imzalayamaz ve geri çekemez', () async {
      await expectLater(
        repository.signAsLandlord(
          contractId: 'contract_006',
          landlordId: ayseId,
          signUrl: signUrl,
        ),
        throwsMessage(onlyLandlordCanSignMessage),
      );
      await expectLater(
        repository.withdrawToDraft(
          contractId: 'contract_003',
          landlordId: ayseId,
        ),
        throwsMessage(onlyLandlordCanWithdrawMessage),
      );
    });

    test('taslak ve aktif sözleşme imzalanamaz', () async {
      await expectLater(
        repository.signAsTenant(
          contractId: 'contract_004',
          tenant: tenantProfile('user_x', 'kiraci.adayi@example.com'),
          signUrl: signUrl,
        ),
        throwsMessage(contractNotOpenForSigningMessage),
      );
      await expectLater(
        repository.signAsTenant(
          contractId: 'contract_001',
          tenant: tenantProfile(mehmetId, mehmetEmail),
          signUrl: signUrl,
        ),
        throwsMessage(contractNotOpenForSigningMessage),
      );
    });

    test('ev sahibi rolü de olan kiracı, başkasının sözleşmesini '
        'imzalayabilir', () async {
      // Ayşe'nin, Ahmet'e (ev sahibi + kiracı rolü) gönderdiği sözleşme.
      final draft = await repository.createContract(
        sampleContract(tenantEmail: ahmetEmail).copyWithLandlord(ayseId),
        landlord: mockUser(ayseId),
      );
      await repository.updateContract(
        draft.copyWith(status: ContractStatus.pending),
        landlord: mockUser(ayseId),
      );

      final signed = await repository.signAsTenant(
        contractId: draft.id,
        tenant: tenantProfile(ahmetId, ahmetEmail),
        signUrl: signUrl,
      );
      expect(signed.tenantId, ahmetId);
      expect(signed.isTenantSigned, isTrue);
      expect(signed.status, ContractStatus.pending);
    });

    test('kimse kendi sözleşmesini kiracı olarak imzalayamaz', () {
      final own = sampleContract(tenantEmail: ahmetEmail)
          .copyWith(status: ContractStatus.pending);
      expect(own.landlordId, ahmetId);
      expect(
        () => checkCanTenantSign(own, userId: ahmetId, userEmail: ahmetEmail),
        throwsMessage(ownContractAsTenantMessage),
      );
    });
  });

  group('geri çek', () {
    test('kiracı imzalamadıysa ev sahibi pending sözleşmeyi taslağa '
        'döndürür ve kiracı artık göremez', () async {
      expect(
        (await repository.watchTenantContracts(emreEmail).first).map(
          (c) => c.id,
        ),
        contains('contract_003'),
      );

      final draft = await repository.withdrawToDraft(
        contractId: 'contract_003',
        landlordId: ahmetId,
      );
      expect(draft.status, ContractStatus.draft);
      expect(draft.isEditable, isTrue);
      expect(
        (await repository.watchTenantContracts(emreEmail).first).map(
          (c) => c.id,
        ),
        isNot(contains('contract_003')),
      );
    });

    test('taslak sözleşme geri çekilemez', () async {
      await expectLater(
        repository.withdrawToDraft(
          contractId: 'contract_004',
          landlordId: ahmetId,
        ),
        throwsMessage(onlyPendingCanBeWithdrawnMessage),
      );
    });
  });
}

extension on Contract {
  /// Testte farklı bir ev sahibine ait sözleşme üretmek için.
  Contract copyWithLandlord(String landlordId) => Contract(
    id: id,
    landlordId: landlordId,
    tenantEmail: tenantEmail,
    propertyAddress: propertyAddress,
    propertyType: propertyType,
    monthlyRent: monthlyRent,
    depositAmount: depositAmount,
    landlordIban: landlordIban,
    paymentMethod: paymentMethod,
    paymentDay: paymentDay,
    startDate: startDate,
    endDate: endDate,
    status: status,
    createdAt: createdAt,
  );
}
