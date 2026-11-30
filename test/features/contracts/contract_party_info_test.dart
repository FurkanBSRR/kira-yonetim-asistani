import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/features/auth/domain/app_user.dart';
import 'package:rental_contract_app/features/contracts/data/contract_repository.dart';
import 'package:rental_contract_app/features/contracts/data/mock_contract_repository.dart';
import 'package:rental_contract_app/features/contracts/domain/contract.dart';
import 'package:rental_contract_app/features/contracts/presentation/contract_detail_screen.dart';
import 'package:rental_contract_app/features/contracts/providers/contract_providers.dart';

import '../../helpers/mock_users.dart';
import 'contract_model_test.dart' show sampleContract;

const String ahmetId = 'user_landlord_001';
const String emreId = 'user_tenant_003';

/// Ahmet'in profilinin değiştirilmiş hali (ör. telefonunu güncelledi).
AppUser ahmetWith({String? fullName, String? phone}) {
  final AppUser base = mockUser(ahmetId);
  return AppUser(
    id: base.id,
    fullName: fullName ?? base.fullName,
    email: base.email,
    tcNo: base.tcNo,
    phone: phone ?? base.phone,
    roles: base.roles,
    createdAt: base.createdAt,
  );
}

void main() {
  group('model', () {
    test('taraf bilgileri fromMap ile okunur', () {
      final map = MockData.contracts.firstWhere(
        (c) => c['id'] == 'contract_006',
      );
      final contract = Contract.fromMap('contract_006', map);
      expect(contract.landlordName, 'Ahmet Yılmaz');
      expect(contract.landlordTcNo, '12345678950');
      expect(contract.landlordPhone, '+90 532 111 22 33');
      expect(contract.tenantName, 'Mehmet Demir');
      expect(contract.tenantTcNo, '34567891238');
      expect(contract.tenantPhone, '+90 555 333 44 55');
    });

    test('eski sözleşmede taraf bilgileri yoksa null kalır', () {
      final contract = Contract.fromMap('eski', sampleContract().toMap());
      expect(contract.landlordName, isNull);
      expect(contract.landlordTcNo, isNull);
      expect(contract.tenantName, isNull);
      expect(contract.tenantPhone, isNull);
    });

    test('mock veriler: ev sahibi bilgisi hepsinde, kiracı bilgisi yalnızca '
        'kiracının imzaladıklarında', () {
      for (final map in MockData.contracts) {
        final c = Contract.fromMap(map['id'] as String, map);
        expect(c.landlordName, isNotNull, reason: c.id);
        expect(c.tenantName != null, c.isTenantSigned, reason: c.id);
      }
    });
  });

  group('mock depo', () {
    late MockContractRepository repository;

    setUp(() => repository = MockContractRepository(delay: Duration.zero));
    tearDown(() => repository.dispose());

    test('sözleşme oluşturulurken ev sahibi bilgileri profilden '
        'kopyalanır', () async {
      final saved = await repository.createContract(
        sampleContract(),
        landlord: mockUser(ahmetId),
      );
      expect(saved.landlordName, 'Ahmet Yılmaz');
      expect(saved.landlordTcNo, '12345678950');
      expect(saved.landlordPhone, '+90 532 111 22 33');
      expect(saved.tenantName, isNull);
    });

    test('her taslak kaydında ve kiracıya gönderirken güncel profil yeniden '
        'kopyalanır; pending olunca sabitlenir', () async {
      final draft = await repository.createContract(
        sampleContract(),
        landlord: mockUser(ahmetId),
      );

      // Ev sahibi profilini güncelledi → taslak kaydı yeni bilgiyi alır.
      final resaved = await repository.updateContract(
        draft,
        landlord: ahmetWith(phone: '+90 532 999 88 77'),
      );
      expect(resaved.landlordPhone, '+90 532 999 88 77');

      // "Kiracıya Gönder" anındaki profil sözleşmeye yazılır.
      final sent = await repository.updateContract(
        resaved.copyWith(status: ContractStatus.pending),
        landlord: ahmetWith(
          fullName: 'Ahmet Can Yılmaz',
          phone: '+90 532 000 11 22',
        ),
      );
      expect(sent.landlordName, 'Ahmet Can Yılmaz');
      expect(sent.landlordPhone, '+90 532 000 11 22');

      // Gönderildikten sonra sözleşme kilitli: bilgiler değiştirilemez.
      await expectLater(
        repository.updateContract(
          sent,
          landlord: ahmetWith(phone: '+90 532 555 55 55'),
        ),
        throwsA(isA<ContractException>()),
      );
      final stored = (await repository.watchLandlordContracts(ahmetId).first)
          .firstWhere((c) => c.id == sent.id);
      expect(stored.landlordName, 'Ahmet Can Yılmaz');
      expect(stored.landlordPhone, '+90 532 000 11 22');
    });

    test(
      'kayıttaki bilgiler değil, verilen güncel profil kullanılır',
      () async {
        // contract_004'te mock veriden gelen bilgiler var; çağıranın
        // sözleşmeye yazdığı değerler yok sayılır.
        final draft = (await repository.watchLandlordContracts(ahmetId).first)
            .firstWhere((c) => c.id == 'contract_004');
        final saved = await repository.updateContract(
          draft.copyWith(landlordName: 'Sahte Ad', landlordTcNo: '11111111110'),
          landlord: mockUser(ahmetId),
        );
        expect(saved.landlordName, 'Ahmet Yılmaz');
        expect(saved.landlordTcNo, '12345678950');
      },
    );

    test('başka bir kullanıcının profiliyle kaydedilemez', () async {
      await expectLater(
        repository.createContract(
          sampleContract(),
          landlord: mockUser('user_landlord_002'),
        ),
        throwsA(
          isA<ContractException>().having(
            (e) => e.message,
            'message',
            'Sözleşmeyi yalnızca ev sahibi kaydedebilir.',
          ),
        ),
      );
    });

    test('kiracı imzalarken kendi bilgileri kopyalanır', () async {
      final signed = await repository.signAsTenant(
        contractId: 'contract_003',
        tenant: mockUser(emreId),
        signUrl: 'data:image/png;base64,iVBORw0KGgo=',
      );
      expect(signed.tenantName, 'Emre Öztürk');
      expect(signed.tenantTcNo, '56789123416');
      expect(signed.tenantPhone, '+90 533 555 66 77');
      // Ev sahibi bilgileri değişmez.
      expect(signed.landlordName, 'Ahmet Yılmaz');
    });
  });

  group('detay ekranı', () {
    Future<void> pumpDetail(
      WidgetTester tester,
      Contract contract,
      UserRole role,
    ) async {
      tester.view.devicePixelRatio = 3.0;
      tester.view.physicalSize = const Size(1080, 2340);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            contractByIdProvider.overrideWith(
              (ref, id) => AsyncData<Contract?>(contract),
            ),
          ],
          child: MaterialApp(
            home: ContractDetailScreen(
              contractId: contract.id,
              viewerRole: role,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Bölümü görünür alana kaydırır (ListView tembel kurulur).
    Future<void> scrollToSection(WidgetTester tester, String section) async {
      await tester.scrollUntilVisible(
        find.byKey(Key(section)),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('detail_list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
    }

    Finder inSection(String section, String text) => find.descendant(
      of: find.byKey(Key(section)),
      matching: find.text(text),
    );

    Contract mockContract(String id) => Contract.fromMap(
      id,
      MockData.contracts.firstWhere((c) => c['id'] == id),
    );

    testWidgets('iki tarafın adı, maskeli TC\'si ve telefonu görünür', (
      tester,
    ) async {
      await pumpDetail(tester, mockContract('contract_006'), UserRole.tenant);

      await scrollToSection(tester, 'detail_landlord');
      expect(inSection('detail_landlord', 'Ahmet Yılmaz'), findsOneWidget);
      expect(inSection('detail_landlord', '*******8950'), findsOneWidget);
      expect(inSection('detail_landlord', '+90 532 111 22 33'), findsOneWidget);
      await scrollToSection(tester, 'detail_tenant');
      expect(inSection('detail_tenant', 'Mehmet Demir'), findsOneWidget);
      expect(inSection('detail_tenant', '*******1238'), findsOneWidget);
      expect(inSection('detail_tenant', '+90 555 333 44 55'), findsOneWidget);
      expect(
        inSection('detail_tenant', 'mehmet.demir@example.com'),
        findsOneWidget,
      );
      // Tam TC numarası hiçbir yerde görünmez.
      expect(find.text('12345678950'), findsNothing);
      expect(find.text('34567891238'), findsNothing);
    });

    testWidgets('kiracı imzalamadıysa yalnızca e-posta ve not görünür', (
      tester,
    ) async {
      await pumpDetail(tester, mockContract('contract_003'), UserRole.landlord);

      await scrollToSection(tester, 'detail_landlord');
      expect(inSection('detail_landlord', 'Ahmet Yılmaz'), findsOneWidget);
      await scrollToSection(tester, 'detail_tenant');
      expect(
        inSection('detail_tenant', 'emre.ozturk@example.com'),
        findsOneWidget,
      );
      expect(
        inSection(
          'detail_tenant',
          'Ad, TC kimlik no ve telefon imza sonrası görünecek.',
        ),
        findsOneWidget,
      );
      expect(inSection('detail_tenant', 'Ad Soyad'), findsNothing);
    });

    testWidgets('eski sözleşmede eksik bilgiler "—" olarak görünür', (
      tester,
    ) async {
      // Taraf bilgileri olmayan, kiracının imzaladığı eski bir sözleşme.
      final old = sampleContract().copyWith(
        id: 'eski',
        status: ContractStatus.active,
        tenantSignUrl: 'https://example.com/t.png',
        landlordSignUrl: 'https://example.com/l.png',
      );
      await pumpDetail(tester, old, UserRole.landlord);

      await scrollToSection(tester, 'detail_landlord');
      expect(inSection('detail_landlord', '—'), findsNWidgets(3));
      await scrollToSection(tester, 'detail_tenant');
      expect(inSection('detail_tenant', '—'), findsNWidgets(3));
    });
  });
}
