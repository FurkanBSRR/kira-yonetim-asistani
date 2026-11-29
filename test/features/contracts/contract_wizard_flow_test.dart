import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rental_contract_app/core/utils/validators.dart';

import '../../helpers/test_app.dart';

Finder byKey(String key) => find.byKey(Key(key));

Future<void> next(WidgetTester tester) =>
    tapVisible(tester, byKey('wizard_next'));

String currentStepTitle(WidgetTester tester) =>
    tester.widget<Text>(byKey('wizard_step_title')).data!;

Future<void> pickStartDateToday(WidgetTester tester) async {
  await tapVisible(tester, byKey('wizard_start_date'));
  final BuildContext dialogContext = tester.element(
    find.byType(DatePickerDialog),
  );
  final String ok = MaterialLocalizations.of(dialogContext).okButtonLabel;
  await tester.tap(find.text(ok));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Ev sahibi "Yeni Sözleşme" butonunu görür', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'ahmet.yilmaz@example.com');

    expect(byKey('home_new_contract'), findsOneWidget);
    expect(find.text('Taslak'), findsOneWidget); // contract_004
  });

  testWidgets('Kiracı butonu görmez ve taslakları göremez', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'mehmet.demir@example.com');

    expect(byKey('home_new_contract'), findsNothing);
    expect(find.text('Aktif'), findsOneWidget); // contract_001
    expect(find.text('Süresi Doldu'), findsOneWidget); // contract_005
    expect(find.text('Taslak'), findsNothing);
  });

  testWidgets('Depozito 3 aylık kirayı aşınca TBK uyarısı çıkar ve '
      'ilerlenemez', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'ahmet.yilmaz@example.com');
    await tapVisible(tester, byKey('home_new_contract'));

    await tester.enterText(
      byKey('wizard_address'),
      'Moda Cad. No: 5 D: 3, Kadıköy / İstanbul',
    );
    await tapVisible(tester, byKey('wizard_property_type'));
    await tester.tap(find.text('Daire').last);
    await tester.pumpAndSettle();
    await next(tester);

    await tester.enterText(byKey('wizard_tenant_email'), 'kiraci@example.com');
    await next(tester);
    expect(currentStepTitle(tester), 'Ödeme Bilgileri');

    await tester.enterText(byKey('wizard_monthly_rent'), '10000');
    await tester.pumpAndSettle();
    expect(find.text('120.000 ₺'), findsOneWidget); // yıllık kira otomatik

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Depozito'),
      '40000',
    );
    await tester.pumpAndSettle();
    expect(find.text(Validators.depositLimitMessage), findsOneWidget);

    await tester.enterText(byKey('wizard_iban'), 'TR180006200119000006672315');
    await tester.enterText(byKey('wizard_payment_day'), '5');
    await next(tester);
    expect(currentStepTitle(tester), 'Ödeme Bilgileri'); // ilerlemedi
  });

  testWidgets('Sihirbaz baştan sona doldurulur ve kiracıya gönderilir', (
    tester,
  ) async {
    await pumpApp(tester);
    await signInAs(tester, 'ahmet.yilmaz@example.com');
    await tapVisible(tester, byKey('home_new_contract'));

    // 1) Mülk
    await tester.enterText(
      byKey('wizard_address'),
      'Göztepe Mah. Bağdat Cad. No: 210 D: 7, Kadıköy / İstanbul',
    );
    await tapVisible(tester, byKey('wizard_property_type'));
    await tester.tap(find.text('Daire').last);
    await tester.pumpAndSettle();
    await next(tester);

    // 2) Kiracı (büyük harf + boşlukla girilir, normalize edilmeli)
    await tester.enterText(
      byKey('wizard_tenant_email'),
      '  Elif.Arslan@Example.com ',
    );
    await next(tester);

    // 3) Ödeme
    await tester.enterText(byKey('wizard_monthly_rent'), '20000');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Depozito'),
      '60000',
    );
    await tester.enterText(
      byKey('wizard_iban'),
      'tr18 0006 2001 1900 0006 6723 15',
    );
    await tester.enterText(byKey('wizard_payment_day'), '5');
    await next(tester);

    // 4) Tarihler: bitiş otomatik 1 yıl sonrası
    expect(currentStepTitle(tester), 'Sözleşme Tarihleri');
    await next(tester);
    expect(currentStepTitle(tester), 'Sözleşme Tarihleri'); // tarih zorunlu
    await pickStartDateToday(tester);
    expect(find.textContaining('Sözleşme süresi: 12 ay'), findsOneWidget);
    await next(tester);

    // 5) Demirbaş
    await tapVisible(tester, find.widgetWithText(FilterChip, 'Kombi'));
    await tester.enterText(byKey('wizard_inventory_input'), 'Şofben');
    await tapVisible(tester, byKey('wizard_inventory_add'));
    await next(tester);

    // 6) Özel şartlar
    await tapVisible(tester, byKey('wizard_term_0'));
    await tester.enterText(
      byKey('wizard_custom_terms'),
      'Bahçe bakımı kiracıya aittir.\n\nOtopark kullanımı dahildir.',
    );
    await next(tester);

    // 7) Özet
    expect(currentStepTitle(tester), 'Özet ve Kaydet');
    expect(find.text('elif.arslan@example.com'), findsOneWidget);
    expect(find.text('240.000 ₺'), findsOneWidget);
    expect(find.text('TR18 0006 2001 1900 0006 6723 15'), findsOneWidget);
    expect(find.text('Şofben'), findsOneWidget);
    expect(find.text('Alt kiralama yapılamaz'), findsOneWidget);
    expect(find.text('Otopark kullanımı dahildir.'), findsOneWidget);

    await tapVisible(tester, byKey('wizard_send'));
    await tapVisible(tester, byKey('confirm_send'));

    // Ana ekran: yeni sözleşme "İmza Bekliyor" etiketiyle listede.
    expect(find.text('Sözleşme kiracıya gönderildi.'), findsOneWidget);
    final Finder newCard = find.ancestor(
      of: find.textContaining('Bağdat Cad.'),
      matching: find.byType(Card),
    );
    expect(newCard, findsOneWidget);
    expect(
      find.descendant(of: newCard, matching: find.text('İmza Bekliyor')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: newCard,
        matching: find.text('Kiracı: elif.arslan@example.com'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Taslak karta dokununca dolu açılır ve kiracıya gönderilir', (
    tester,
  ) async {
    await pumpApp(tester);
    await signInAs(tester, 'ahmet.yilmaz@example.com');

    await tapVisible(tester, find.textContaining('Bostanlı Mah.'));
    expect(find.text('Taslağı Düzenle'), findsOneWidget);
    expect(find.textContaining('Bostanlı Mah.'), findsOneWidget);

    // Tüm adımlar dolu olduğu için doğrudan özete ilerlenebilir.
    for (int i = 0; i < 6; i++) {
      await next(tester);
    }
    expect(currentStepTitle(tester), 'Özet ve Kaydet');
    expect(find.text('Aidat kiracıya aittir'), findsOneWidget);

    await tapVisible(tester, byKey('wizard_send'));
    await tapVisible(tester, byKey('confirm_send'));

    final Finder card = find.ancestor(
      of: find.textContaining('Bostanlı Mah.'),
      matching: find.byType(Card),
    );
    expect(
      find.descendant(of: card, matching: find.text('İmza Bekliyor')),
      findsOneWidget,
    );
    expect(find.text('Taslak'), findsNothing);
    // Artık taslak olmadığı için kart tıklanamaz.
    expect(
      find.descendant(of: card, matching: find.text('Düzenlemek için dokunun')),
      findsNothing,
    );
  });

  testWidgets('Taslak düzenlenip yine taslak olarak kaydedilir', (
    tester,
  ) async {
    await pumpApp(tester);
    await signInAs(tester, 'ahmet.yilmaz@example.com');

    await tapVisible(tester, find.textContaining('Bostanlı Mah.'));
    await next(tester);
    await next(tester);
    await tester.enterText(byKey('wizard_monthly_rent'), '16000');
    for (int i = 0; i < 4; i++) {
      await next(tester);
    }
    await tapVisible(tester, byKey('wizard_save_draft'));

    expect(find.text('Sözleşme taslak olarak kaydedildi.'), findsOneWidget);
    final Finder card = find.ancestor(
      of: find.textContaining('Bostanlı Mah.'),
      matching: find.byType(Card),
    );
    expect(
      find.descendant(of: card, matching: find.text('16.000 ₺ / ay')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('Taslak')),
      findsOneWidget,
    );
  });
}
