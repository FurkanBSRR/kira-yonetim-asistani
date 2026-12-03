import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

Finder byKey(String key) => find.byKey(Key(key));

/// Ana ekran listesini kaydırıp sözleşmeyi, sonra ödemeler ekranını açar.
Future<void> openPayments(WidgetTester tester, String contractId) async {
  final Finder card = find.byKey(ValueKey(contractId));
  await tester.scrollUntilVisible(
    card,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tapVisible(tester, card);
  await tester.scrollUntilVisible(
    byKey('detail_payments_open'),
    200,
    scrollable: find
        .descendant(of: byKey('detail_list'), matching: find.byType(Scrollable))
        .first,
  );
  await tester.pumpAndSettle();
  await tapVisible(tester, byKey('detail_payments_open'));
  expect(find.text('Kira Ödemeleri'), findsOneWidget);
}

/// Ödemeler listesini kaydırıp öğeyi görünür yapar.
Future<void> scrollPayments(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find
        .descendant(
          of: byKey('payments_list'),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

Future<void> backToHomeAndSignOut(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  for (int i = 0; i < 2; i++) {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }
  await tapVisible(tester, byKey('home_sign_out'));
}

/// Ayın durum etiketindeki metin (dekont etiketleri hariç).
Finder statusIn(String monthId, String label) => find.descendant(
  of: byKey('pay_status_$monthId'),
  matching: find.text(label),
);

void main() {
  testWidgets('kiracı 2 aylık dekont yükler, ev sahibi onaylar', (
    tester,
  ) async {
    await pumpApp(tester);
    await signInAs(tester, 'mehmet.demir@example.com');
    await openPayments(tester, 'contract_001');

    expect(find.text('7 / 12 ay ödendi'), findsOneWidget);
    // Ekim eksik ödeme: kalan 5.000 ₺ tamamlanabilir.
    await scrollPayments(tester, byKey('pay_topup_2026-10'));
    expect(find.textContaining('Kalan 5.000 ₺'), findsWidgets);

    // Aralık: 2 aylık (Aralık + Ocak) peşin ödeme.
    await scrollPayments(tester, byKey('pay_upload_2026-12'));
    await tapVisible(tester, byKey('pay_upload_2026-12'));
    expect(find.text('Ne kadar ödüyorsunuz?'), findsOneWidget);
    // Yalnızca kiranın katları: Aralık–Şubat arası en fazla 3 ay.
    expect(byKey('upload_months_3'), findsOneWidget);
    expect(byKey('upload_months_4'), findsNothing);
    await tapVisible(tester, byKey('upload_months_2'));
    await tapVisible(tester, byKey('receipt_source_gallery'));

    expect(
      find.text('Dekont gönderildi. Ev sahibinin onayı bekleniyor.'),
      findsOneWidget,
    );
    await scrollPayments(tester, byKey('pay_2027-01'));
    expect(statusIn('2026-12', 'Onay Bekliyor'), findsOneWidget);
    expect(statusIn('2027-01', 'Onay Bekliyor'), findsOneWidget);
    expect(find.textContaining('50.000 ₺ (2 aylık)'), findsWidgets);
    await backToHomeAndSignOut(tester);

    // Ev sahibi (Ahmet) Aralık dekontunu onaylar.
    await signInAs(tester, 'ahmet.yilmaz@example.com');
    await openPayments(tester, 'contract_001');
    await scrollPayments(tester, byKey('pay_review_2026-12'));
    await tapVisible(tester, byKey('pay_review_2026-12'));
    expect(find.text('Dekont'), findsOneWidget);
    expect(byKey('receipt_image'), findsOneWidget);
    await tapVisible(tester, byKey('receipt_confirm'));

    expect(find.text('Ödeme onaylandı.'), findsOneWidget);
    await scrollPayments(tester, byKey('pay_2027-01'));
    expect(statusIn('2026-12', 'Ödendi'), findsOneWidget);
    expect(statusIn('2027-01', 'Ödendi'), findsOneWidget);
  });

  testWidgets('ev sahibi eksik ödeme işaretler, kiracı kalanı tamamlar', (
    tester,
  ) async {
    await pumpApp(tester);
    await signInAs(tester, 'ahmet.yilmaz@example.com');
    await openPayments(tester, 'contract_001');

    // Kasım dekontu (25.000 ₺) eksik: 22.000 ₺ geldi.
    await scrollPayments(tester, byKey('pay_review_2026-11'));
    await tapVisible(tester, byKey('pay_review_2026-11'));
    await tapVisible(tester, byKey('receipt_short'));
    await tester.enterText(byKey('short_amount'), '25000');
    await tapVisible(tester, byKey('short_submit'));
    expect(find.textContaining('arasında olmalıdır'), findsOneWidget);
    await tester.enterText(byKey('short_amount'), '22000');
    await tapVisible(tester, byKey('short_submit'));
    expect(find.textContaining('Eksik ödeme kaydedildi'), findsOneWidget);
    await scrollPayments(tester, byKey('pay_2026-11'));
    expect(statusIn('2026-11', 'Eksik Ödeme'), findsOneWidget);
    await backToHomeAndSignOut(tester);

    // Kiracı 3.000 ₺ tamamlama dekontu yükler.
    await signInAs(tester, 'mehmet.demir@example.com');
    await openPayments(tester, 'contract_001');
    await scrollPayments(tester, byKey('pay_topup_2026-11'));
    expect(find.text("Kalan 3.000 ₺'yi Tamamla"), findsOneWidget);
    await tapVisible(tester, byKey('pay_topup_2026-11'));
    expect(find.text('Kalan tutarı tamamla'), findsOneWidget);
    expect(byKey('upload_months_1'), findsNothing); // tutar seçilemez
    await tapVisible(tester, byKey('receipt_source_pdf'));
    // Örnek dosya PNG olduğu için yine yüklenir; tür içerikten anlaşılır.
    await scrollPayments(tester, byKey('pay_2026-11'));
    expect(statusIn('2026-11', 'Onay Bekliyor'), findsOneWidget);
    expect(
      find.descendant(
        of: byKey('pay_2026-11'),
        matching: find.textContaining('Tamamlama • 3.000 ₺'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('ev sahibi nedenini yazarak reddeder, kiracı nedeni görür', (
    tester,
  ) async {
    await pumpApp(tester);
    await signInAs(tester, 'ahmet.yilmaz@example.com');
    await openPayments(tester, 'contract_001');

    await scrollPayments(tester, byKey('pay_review_2026-11'));
    await tapVisible(tester, byKey('pay_review_2026-11'));
    await tapVisible(tester, byKey('receipt_reject'));
    await tester.enterText(byKey('reject_note'), 'Kısa');
    await tapVisible(tester, byKey('reject_submit'));
    expect(find.textContaining('en az 10'), findsOneWidget);
    await tester.enterText(byKey('reject_note'), 'Hesabıma ödeme gelmedi.');
    await tapVisible(tester, byKey('reject_submit'));
    await backToHomeAndSignOut(tester);

    await signInAs(tester, 'mehmet.demir@example.com');
    await openPayments(tester, 'contract_001');
    await scrollPayments(tester, byKey('pay_rejected_2026-11'));
    expect(
      find.text('Son dekont reddedildi: Hesabıma ödeme gelmedi.'),
      findsOneWidget,
    );
    expect(byKey('pay_upload_2026-11'), findsOneWidget);
  });

  testWidgets('gecikmiş ay uyarısı ve elden ödeme', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'ayse.kaya@example.com');
    await openPayments(tester, 'contract_002');

    // Zeynep'in Aralık kirası (ödeme günü 1) gecikti.
    expect(byKey('payments_overdue'), findsOneWidget);
    await scrollPayments(tester, byKey('pay_cash_2026-12'));
    expect(statusIn('2026-12', 'Gecikti'), findsOneWidget);
    await tapVisible(tester, byKey('pay_cash_2026-12'));
    await tapVisible(tester, byKey('pay_cash_confirm'));
    expect(statusIn('2026-12', 'Ödendi'), findsOneWidget);
    // Özet kartı listenin en üstünde; kaydırıp bakılır.
    await tester.scrollUntilVisible(
      byKey('payments_summary'),
      -200,
      scrollable: find
          .descendant(
            of: byKey('payments_list'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('12 / 12 ay ödendi'), findsOneWidget);
    expect(byKey('payments_overdue'), findsNothing);
  });
}
