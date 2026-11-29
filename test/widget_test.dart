import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/features/auth/data/mock_auth_repository.dart';

import 'helpers/test_app.dart';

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
    expect(find.text('Merhaba, Ahmet'), findsOneWidget);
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

  testWidgets('Kayıt formu boş gönderilince alan hataları görünür', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapVisible(tester, find.byKey(const Key('login_register_link')));

    // Kayıtta artık rol seçimi yok.
    expect(find.byKey(const Key('role_landlord')), findsNothing);
    await tapVisible(tester, find.byKey(const Key('register_submit')));

    expect(find.text('Ad soyad alanı zorunludur.'), findsOneWidget);
    expect(find.text('TC kimlik numarası zorunludur.'), findsOneWidget);
  });

  testWidgets('Kayıt sonrası rol seçilir ve ana ekrana geçilir', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapVisible(tester, find.byKey(const Key('login_register_link')));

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

    // İlk giriş: rol seçim ekranı. Seçim yapmadan devam edilemez.
    expect(find.text('Hoş geldiniz, Elif'), findsOneWidget);
    final Finder submit = find.byKey(const Key('role_selection_submit'));
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    await tapVisible(tester, find.byKey(const Key('role_tenant')));
    await tapVisible(tester, submit);

    expect(find.text('Sözleşmelerim'), findsOneWidget);
    expect(find.text('Merhaba, Elif'), findsOneWidget);
    expect(find.text('Kiracı'), findsOneWidget);
    expect(find.textContaining('elif.arslan@example.com'), findsOneWidget);
    // Tek rollü kullanıcıda geçiş butonu yok, kiracı "Yeni Sözleşme" görmez.
    expect(find.byKey(const Key('home_role_switch')), findsNothing);
    expect(find.byKey(const Key('home_new_contract')), findsNothing);

    // Sonradan ev sahibi rolü eklenir ve görünüm ev sahibine geçer.
    await tapVisible(tester, find.byKey(const Key('home_menu')));
    await tapVisible(tester, find.byKey(const Key('home_add_role_landlord')));
    await tapVisible(tester, find.byKey(const Key('home_add_role_confirm')));

    expect(find.text('Ev Sahibi rolü hesabınıza eklendi.'), findsOneWidget);
    expect(find.byKey(const Key('home_role_switch')), findsOneWidget);
    expect(find.byKey(const Key('home_new_contract')), findsOneWidget);
    // İki rolü olan kullanıcıda menü (eklenecek rol kalmadığı için) gizlenir.
    expect(find.byKey(const Key('home_menu')), findsNothing);
  });

  testWidgets('İki rollü kullanıcı Ev Sahibi ve Kiracı görünümü arasında '
      'geçer', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'ahmet.yilmaz@example.com');

    // Varsayılan görünüm: Ev Sahibi.
    expect(find.byKey(const Key('home_role_switch')), findsOneWidget);
    expect(find.byKey(const Key('home_new_contract')), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('home_role_tenant')));
    expect(find.byKey(const Key('home_new_contract')), findsNothing);
    expect(
      find.textContaining('Size gönderilmiş bir sözleşme bulunmuyor'),
      findsOneWidget,
    );

    // Çıkış yapıp tekrar girince son görünüm (Kiracı) hatırlanır.
    await tapVisible(tester, find.byKey(const Key('home_sign_out')));
    await signInAs(tester, 'ahmet.yilmaz@example.com');
    expect(find.byKey(const Key('home_new_contract')), findsNothing);

    await tapVisible(tester, find.byKey(const Key('home_role_landlord')));
    expect(find.byKey(const Key('home_new_contract')), findsOneWidget);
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
