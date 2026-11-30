import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

Finder byKey(String key) => find.byKey(Key(key));

Finder card(String contractId) => find.byKey(ValueKey(contractId));

/// Ana ekran listesini (gerekirse) kaydırıp kartı görünür yapar.
Future<void> scrollHomeTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

/// Ana ekrandaki sözleşme kartına dokunup detay ekranını açar.
Future<void> openContract(WidgetTester tester, String contractId) async {
  await scrollHomeTo(tester, card(contractId));
  await tapVisible(tester, card(contractId));
  expect(find.text('Sözleşme Detayı'), findsOneWidget);
}

/// Detay listesini öğe görünene kadar kaydırır (en dıştaki Scrollable).
Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find
        .descendant(of: byKey('detail_list'), matching: find.byType(Scrollable))
        .first,
  );
  await tester.pumpAndSettle();
}

/// Verilen formdaki öğeye kaydırıp dokunur.
Future<void> tapInList(
  WidgetTester tester,
  String listKey,
  Finder finder,
) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find
        .descendant(of: byKey(listKey), matching: find.byType(Scrollable))
        .first,
  );
  await tester.pumpAndSettle();
  await tapVisible(tester, finder);
}

/// İmza alanına parmakla dalgalı bir imza çizer.
Future<void> drawSignature(WidgetTester tester) async {
  final Offset center = tester.getCenter(byKey('signature_pad'));
  final TestGesture gesture = await tester.startGesture(
    center - const Offset(110, 0),
  );
  for (int i = 0; i < 12; i++) {
    await gesture.moveBy(Offset(18, i.isEven ? 14 : -14));
  }
  await gesture.up();
  await tester.pump();
}

/// PNG üretimi motor tarafında gerçek zamanlı çalışır.
Future<void> settleWithRealAsync(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// İmza ekranında: çiz, onay kutusunu işaretle, kaydet.
Future<void> signOnPad(WidgetTester tester) async {
  expect(find.text('Taahhütnameyi İmzala'), findsOneWidget);
  await drawSignature(tester);
  await tester.tap(byKey('signature_accept'));
  await tester.pump();
  await tester.tap(byKey('signature_save'));
  await settleWithRealAsync(tester);
}

/// SnackBar'ın kapanmasını bekler, ana ekrana döner ve çıkış yapar.
Future<void> signOutFromDetail(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
  await tapVisible(tester, byKey('home_sign_out'));
}

/// İtiraz penceresine not yazıp gönderir.
Future<void> submitObjection(WidgetTester tester, String text) async {
  await tester.enterText(byKey('objection_field'), text);
  await tester.tap(byKey('objection_submit'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('ev sahibi talep eder → kiracı itiraz eder → ev sahibi yeniden '
      'gönderir → kiracı imzalar', (tester) async {
    await pumpApp(tester);

    // 1) Ev sahibi (Ahmet): 30 gün dolmuş, kartta ipucu var; talep açar.
    await signInAs(tester, 'ahmet.yilmaz@example.com');
    await scrollHomeTo(tester, card('contract_001'));
    expect(
      find.descendant(
        of: card('contract_001'),
        matching: find.text('Tahliye taahhütnamesi gönderebilirsiniz'),
      ),
      findsOneWidget,
    );
    await openContract(tester, 'contract_001');
    await scrollTo(tester, byKey('detail_eviction_request'));
    await tapVisible(tester, byKey('detail_eviction_request'));
    expect(find.text('Taahhütname Talebi'), findsOneWidget);
    expect(byKey('eviction_request_error'), findsNothing);
    await tapInList(
      tester,
      'eviction_request_form',
      byKey('eviction_request_send'),
    );
    await signOnPad(tester);
    expect(
      find.text('Tahliye taahhütnamesi talebi kiracıya gönderildi.'),
      findsOneWidget,
    );
    await scrollTo(tester, byKey('detail_eviction_cancel'));
    expect(find.text('Kiracının yanıtı bekleniyor'), findsOneWidget);
    // Ev sahibi imzaladı, kiracının imzası bekleniyor.
    expect(
      find.descendant(
        of: byKey('detail_eviction_signature'),
        matching: find.text('İmza bekleniyor'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: byKey('detail_eviction_signature_landlord'),
        matching: byKey('signature_image_memory'),
      ),
      findsOneWidget,
    );
    await signOutFromDetail(tester);

    // 2) Kiracı (Mehmet): kartta "imzanızı bekliyor"; itiraz eder.
    await signInAs(tester, 'mehmet.demir@example.com');
    await scrollHomeTo(tester, card('contract_001'));
    expect(
      find.descendant(
        of: card('contract_001'),
        matching: find.text('Tahliye taahhütnamesi imzanızı bekliyor'),
      ),
      findsOneWidget,
    );
    await openContract(tester, 'contract_001');
    await scrollTo(tester, byKey('detail_eviction_review'));
    await tapVisible(tester, byKey('detail_eviction_review'));
    await tapInList(tester, 'eviction_form', byKey('eviction_object'));
    // Kısa not kabul edilmez.
    await submitObjection(tester, 'Olmaz');
    expect(find.textContaining('en az 10'), findsOneWidget);
    await submitObjection(tester, 'Tahliye tarihini Haziran olarak istiyorum.');
    expect(find.text('İtirazınız ev sahibine iletildi.'), findsOneWidget);
    await scrollTo(tester, byKey('detail_eviction_objection'));
    await signOutFromDetail(tester);

    // 3) Ev sahibi: itirazı görür, yeniden gönderir.
    await signInAs(tester, 'ahmet.yilmaz@example.com');
    await scrollHomeTo(tester, card('contract_001'));
    expect(
      find.descendant(
        of: card('contract_001'),
        matching: find.text('Kiracı tahliye taahhütnamesine itiraz etti'),
      ),
      findsOneWidget,
    );
    await openContract(tester, 'contract_001');
    await scrollTo(tester, byKey('detail_eviction_resend'));
    expect(
      find.textContaining('Tahliye tarihini Haziran olarak istiyorum.'),
      findsOneWidget,
    );
    await tapVisible(tester, byKey('detail_eviction_resend'));
    expect(byKey('eviction_request_objection'), findsOneWidget);
    await tapInList(
      tester,
      'eviction_request_form',
      byKey('eviction_request_send'),
    );
    await signOnPad(tester);
    await signOutFromDetail(tester);

    // 4) Kiracı imzalar; tarihler, imza ve PDF görünür.
    await signInAs(tester, 'mehmet.demir@example.com');
    await openContract(tester, 'contract_001');
    await scrollTo(tester, byKey('detail_eviction_review'));
    await tapVisible(tester, byKey('detail_eviction_review'));
    await tapInList(tester, 'eviction_form', byKey('eviction_sign'));
    await signOnPad(tester);

    expect(find.text('Tahliye taahhütnamesini imzaladınız.'), findsOneWidget);
    await scrollTo(tester, byKey('detail_eviction_pdf'));
    // İki imza da var: önce ev sahibi, sonra kiracı.
    for (final String key in [
      'detail_eviction_signature_landlord',
      'detail_eviction_signature',
    ]) {
      expect(
        find.descendant(
          of: byKey(key),
          matching: byKey('signature_image_memory'),
        ),
        findsOneWidget,
        reason: key,
      );
    }
    expect(byKey('detail_eviction_review'), findsNothing);
  });

  testWidgets('kiracı sözleşmeye itiraz eder → sözleşme taslağa döner ve ev '
      'sahibi notu görür', (tester) async {
    await pumpApp(tester);

    // Emre, contract_003'e (imza bekliyor) itiraz eder.
    await signInAs(tester, 'emre.ozturk@example.com');
    await openContract(tester, 'contract_003');
    await tapVisible(tester, byKey('detail_object'));
    await submitObjection(tester, 'Depozito konuştuğumuzdan yüksek yazılmış.');

    // Detay kapanır, sözleşme kiracının listesinden çıkar.
    expect(find.text('Sözleşmelerim'), findsOneWidget);
    expect(
      find.textContaining('İtirazınız ev sahibine iletildi'),
      findsOneWidget,
    );
    expect(card('contract_003'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tapVisible(tester, byKey('home_sign_out'));

    // Ahmet: taslak kartında ve sihirbazda itiraz notu.
    await signInAs(tester, 'ahmet.yilmaz@example.com');
    await scrollHomeTo(tester, card('contract_003'));
    expect(
      find.descendant(
        of: card('contract_003'),
        matching: byKey('card_objection'),
      ),
      findsOneWidget,
    );
    await tapVisible(tester, card('contract_003'));
    expect(find.text('Taslağı Düzenle'), findsOneWidget);
    expect(byKey('wizard_objection'), findsOneWidget);
    expect(
      find.textContaining('Depozito konuştuğumuzdan yüksek yazılmış.'),
      findsOneWidget,
    );
  });

  testWidgets('imzalı taahhüdü ev sahibi görür; PDF butonları yerinde', (
    tester,
  ) async {
    await pumpApp(tester);
    await signInAs(tester, 'ayse.kaya@example.com');

    // contract_002: Zeynep taahhüdü imzalamış.
    await openContract(tester, 'contract_002');
    expect(byKey('detail_pdf'), findsOneWidget);
    await scrollTo(tester, byKey('detail_eviction_pdf'));
    expect(
      find.descendant(
        of: byKey('detail_eviction'),
        matching: find.text('31.12.2026'),
      ),
      findsOneWidget,
    );
    expect(byKey('detail_eviction_request'), findsNothing);
  });

  testWidgets('talep yoksa kiracı bilgi notu görür; bekleyen sözleşmede '
      'bölüm yok', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'mehmet.demir@example.com');

    await openContract(tester, 'contract_001');
    await scrollTo(tester, byKey('detail_eviction'));
    expect(
      find.text('Ev sahibi tahliye taahhütnamesi talep etmedi.'),
      findsOneWidget,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await openContract(tester, 'contract_006');
    await scrollTo(tester, byKey('detail_signature_landlord'));
    expect(byKey('detail_eviction'), findsNothing);
  });
}
