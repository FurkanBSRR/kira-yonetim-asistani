import 'package:flutter_test/flutter_test.dart';
import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/features/contracts/domain/contract.dart';

Contract sampleContract({
  String tenantEmail = 'kiraci@example.com',
  double monthlyRent = 20000,
}) {
  return Contract(
    id: '',
    landlordId: 'user_landlord_001',
    tenantEmail: tenantEmail,
    propertyAddress: 'Moda Cad. No: 1 D: 2, Kadıköy / İstanbul',
    propertyType: PropertyType.apartment,
    monthlyRent: monthlyRent,
    depositAmount: monthlyRent * 2,
    landlordIban: 'TR180006200119000006672315',
    paymentMethod: PaymentMethod.bankTransfer,
    paymentDay: 5,
    startDate: DateTime(2027, 1, 1),
    endDate: DateTime(2028, 1, 1),
    status: ContractStatus.draft,
    createdAt: DateTime(2026, 11, 29),
  );
}

void main() {
  test('yearlyRent her zaman monthlyRent * 12 olarak hesaplanır', () {
    final contract = sampleContract(monthlyRent: 17500);
    expect(contract.yearlyRent, 210000);
    expect(contract.toMap()['yearlyRent'], 210000);
  });

  test('tenantEmail trim edilip küçük harfe çevrilir', () {
    final contract = sampleContract(tenantEmail: '  Elif.ARSLAN@Example.com ');
    expect(contract.tenantEmail, 'elif.arslan@example.com');
    expect(contract.toMap()['tenantEmail'], 'elif.arslan@example.com');
  });

  // tenantSignedAt / landlordSignedAt şemada var ama istemci yazmaz:
  // Firebase adımında sunucu (FieldValue.serverTimestamp()) yazacak.
  test('toMap alanları Firestore şemasıyla aynıdır (imza tarihleri hariç)', () {
    expect(sampleContract().toMap().keys.toSet(), {
      'landlordId',
      'tenantId',
      'tenantEmail',
      'propertyAddress',
      'propertyType',
      'daskPolicyNo',
      'monthlyRent',
      'yearlyRent',
      'depositAmount',
      'landlordIban',
      'paymentMethod',
      'paymentDay',
      'startDate',
      'endDate',
      'inventoryList',
      'specialTerms',
      'status',
      'landlordSignUrl',
      'tenantSignUrl',
      'createdAt',
    });
  });

  test('mock veriler modele hatasız okunur ve geri yazılır', () {
    for (final map in MockData.contracts) {
      final contract = Contract.fromMap(map['id'] as String, map);
      final roundTrip = Contract.fromMap(contract.id, contract.toMap());
      expect(roundTrip.toMap(), contract.toMap(), reason: contract.id);
      expect(contract.yearlyRent, map['yearlyRent'], reason: contract.id);
    }
  });

  test('imza tarihleri okunur; boşsa null kalır', () {
    final signed = MockData.contracts.firstWhere(
      (c) => c['id'] == 'contract_006',
    );
    final contract = Contract.fromMap('contract_006', signed);
    expect(contract.tenantSignedAt, DateTime(2026, 11, 29, 18, 20));
    expect(contract.landlordSignedAt, isNull);
    expect(contract.isTenantSigned, isTrue);
    expect(contract.isLandlordSigned, isFalse);
    expect(contract.canWithdraw, isFalse);

    final unsigned = sampleContract().copyWith(status: ContractStatus.pending);
    expect(unsigned.tenantSignedAt, isNull);
    expect(unsigned.canWithdraw, isTrue);
  });

  test('yalnızca taslaklar düzenlenebilir', () {
    expect(sampleContract().isEditable, isTrue);
    for (final status in [
      ContractStatus.pending,
      ContractStatus.active,
      ContractStatus.expired,
    ]) {
      expect(
        sampleContract().copyWith(status: status).isEditable,
        isFalse,
        reason: status.value,
      );
    }
  });
}
