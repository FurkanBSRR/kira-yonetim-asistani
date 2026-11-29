import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/features/auth/data/mock_auth_repository.dart';
import 'package:rental_contract_app/features/auth/providers/auth_providers.dart';
import 'package:rental_contract_app/main.dart';

Future<void> pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWith((ref) {
          final repository = MockAuthRepository(delay: Duration.zero);
          ref.onDispose(repository.dispose);
          return repository;
        }),
      ],
      child: const RentalContractApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Uygulama giriş ekranıyla açılır', (tester) async {
    await pumpApp(tester);
    expect(find.byKey(const Key('login_submit')), findsOneWidget);
    expect(find.text('Hesabınıza giriş yapın'), findsOneWidget);
  });

  testWidgets('Demo hesapla giriş yapılır ve çıkış yapılır', (tester) async {
    await pumpApp(tester);

    await tester.enterText(
      find.byKey(const Key('login_email')),
      'ahmet.yilmaz@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('login_password')),
      MockAuthRepository.demoPassword,
    );
    await tapVisible(tester, find.byKey(const Key('login_submit')));

    expect(find.text('Sözleşmelerim'), findsOneWidget);
    expect(find.text('Ahmet Yılmaz'), findsOneWidget);
    expect(find.text('Ev Sahibi'), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('home_sign_out')));
    expect(find.byKey(const Key('login_submit')), findsOneWidget);
  });

  testWidgets('Hatalı şifrede Türkçe SnackBar gösterilir', (tester) async {
    await pumpApp(tester);

    await tester.enterText(
      find.byKey(const Key('login_email')),
      'ahmet.yilmaz@example.com',
    );
    await tester.enterText(find.byKey(const Key('login_password')), 'yanlis1');
    await tapVisible(tester, find.byKey(const Key('login_submit')));

    expect(find.text('E-posta adresi veya şifre hatalı.'), findsOneWidget);
  });

  testWidgets('Kayıt formu boş gönderilince rol ve alan hataları görünür', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapVisible(tester, find.byKey(const Key('login_register_link')));
    await tapVisible(tester, find.byKey(const Key('register_submit')));

    expect(
      find.text('Lütfen rolünüzü seçin: Ev Sahibi veya Kiracı.'),
      findsOneWidget,
    );
    expect(find.text('Ad soyad alanı zorunludur.'), findsOneWidget);
    expect(find.text('TC kimlik numarası zorunludur.'), findsOneWidget);
  });

  testWidgets('Geçerli kayıt sonrası ana ekrana geçilir', (tester) async {
    await pumpApp(tester);
    await tapVisible(tester, find.byKey(const Key('login_register_link')));

    await tapVisible(tester, find.byKey(const Key('role_tenant')));
    await tester.enterText(
      find.byKey(const Key('register_full_name')),
      'Elif Arslan',
    );
    await tester.enterText(
      find.byKey(const Key('register_email')),
      'elif.arslan@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('register_tc_no')),
      '10000000146',
    );
    await tester.enterText(
      find.byKey(const Key('register_phone')),
      '0544 123 45 67',
    );
    await tester.enterText(
      find.byKey(const Key('register_password')),
      'gizli123',
    );
    await tester.enterText(
      find.byKey(const Key('register_confirm_password')),
      'gizli123',
    );
    await tapVisible(tester, find.byKey(const Key('register_submit')));

    expect(find.text('Sözleşmelerim'), findsOneWidget);
    expect(find.text('Elif Arslan'), findsOneWidget);
    expect(find.text('Kiracı'), findsOneWidget);
    expect(find.text('+90 544 123 45 67'), findsOneWidget);
  });

  test('Örnek sözleşmeler depozito sınırına uyar (en fazla 3 aylık kira)', () {
    for (final contract in MockData.contracts) {
      final double rent = contract['monthlyRent'] as double;
      final double deposit = contract['depositAmount'] as double;
      expect(deposit <= rent * 3, isTrue, reason: contract['id'] as String);
      expect(contract['yearlyRent'], rent * 12);
    }
  });
}
