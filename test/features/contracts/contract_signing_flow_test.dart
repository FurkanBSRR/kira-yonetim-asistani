import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

Finder byKey(String key) => find.byKey(Key(key));

Finder card(String contractId) => find.byKey(ValueKey(contractId));

/// Ana ekrandaki sözleşme kartına dokunup detay ekranını açar.
Future<void> openContract(WidgetTester tester, String contractId) async {
  await tapVisible(tester, card(contractId));
  expect(find.text('Sözleşme Detayı'), findsOneWidget);
}

/// Sistem geri tuşu (Android geri / iOS kaydırma ile aynı yol).
Future<void> goBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

/// Detay listesini (tembel kurulan ListView) öğe görünene kadar kaydırır.
/// IBAN alanındaki SelectableText'in kendi Scrollable'ı olduğu için
/// listenin en dıştaki Scrollable'ı seçilir.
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

/// PNG üretimi motor tarafında gerçek zamanlı çalışır; test saatini
/// ilerletirken gerçek asenkron işlerin de bitmesine izin verir.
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
Future<void> signOnScreen(WidgetTester tester) async {
  expect(find.text('Sözleşmeyi İmzala'), findsWidgets);
  ButtonStyleButton save() =>
      tester.widget<ButtonStyleButton>(byKey('signature_save'));

  // Boş imza ve onaysız kaydedilemez.
  expect(save().onPressed, isNull);
  await drawSignature(tester);
  expect(save().onPressed, isNull);
  await tester.tap(byKey('signature_accept'));
  await tester.pump();
  expect(save().onPressed, isNotNull);

  await tester.tap(byKey('signature_save'));
  await settleWithRealAsync(tester);
}

Future<void> signOutFromHome(WidgetTester tester) async {
  // Önceki SnackBar alttaki butonları örtmesin diye kapanmasını bekle.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  await goBack(tester);
  await tester.pumpAndSettle();
  await tapVisible(tester, byKey('home_sign_out'));
}

void main() {
  testWidgets(
    'kiracı imzalar → ev sahibi imzalar → sözleşme aktif ve kilitli',
    (tester) async {
      await pumpApp(tester);

      // 1) Kiracı (Emre) contract_003'ü inceler ve imzalar.
      await signInAs(tester, 'emre.ozturk@example.com');
      expect(
        find.descendant(
          of: card('contract_003'),
          matching: find.text('İncelemek ve imzalamak için dokunun'),
        ),
        findsOneWidget,
      );
      await openContract(tester, 'contract_003');

      // Tüm bölümler, demirbaşlar ve özel şartlar listelenir.
      for (final String text in [
        'Mülk Bilgileri',
        'Ödeme Bilgileri',
        'TR18 0006 2001 1900 0006 6723 15',
        'Klima',
        'Ev sahibinin yazılı izni olmadan tadilat yapılamaz',
      ]) {
        await scrollTo(tester, find.text(text));
        expect(find.text(text), findsOneWidget, reason: text);
      }
      await scrollTo(tester, byKey('detail_signature_landlord'));
      expect(find.text('İmza bekleniyor'), findsNWidgets(2));
      expect(byKey('detail_withdraw'), findsNothing);

      await tapVisible(tester, byKey('detail_sign'));
      await signOnScreen(tester);

      expect(find.text('Sözleşme Detayı'), findsOneWidget);
      expect(
        find.text('Sözleşmeyi imzaladınız. Ev sahibinin imzası bekleniyor.'),
        findsWidgets,
      );
      expect(byKey('detail_sign'), findsNothing);
      await scrollTo(tester, byKey('detail_signature_landlord'));
      expect(byKey('signature_image_memory'), findsOneWidget);
      expect(find.text('İmza bekleniyor'), findsOneWidget); // ev sahibi

      // 2) Ev sahibi (Ahmet) imzalar; geri çekme artık mümkün değil.
      await signOutFromHome(tester);
      await signInAs(tester, 'ahmet.yilmaz@example.com');
      expect(
        find.descendant(
          of: card('contract_003'),
          matching: find.text('İmzanız bekleniyor, dokunun'),
        ),
        findsOneWidget,
      );
      await openContract(tester, 'contract_003');
      expect(byKey('detail_withdraw'), findsNothing);
      expect(find.text('İmzala ve Onayla'), findsOneWidget);

      await tapVisible(tester, byKey('detail_sign'));
      await signOnScreen(tester);

      expect(
        find.text('Sözleşme imzalandı. Artık aktif ve düzenlemeye kilitli.'),
        findsOneWidget,
      );
      expect(byKey('detail_locked'), findsOneWidget);
      expect(byKey('detail_sign'), findsNothing);
      expect(find.text('İmza bekleniyor'), findsNothing);

      await goBack(tester);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: card('contract_003'), matching: find.text('Aktif')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'kiracı imzalamadıysa ev sahibi "Geri Çek" ile taslağa döndürür',
    (tester) async {
      await pumpApp(tester);
      await signInAs(tester, 'ahmet.yilmaz@example.com');
      expect(find.text('Taslak'), findsOneWidget); // contract_004

      await openContract(tester, 'contract_003');
      expect(byKey('detail_sign'), findsNothing);
      await tapVisible(tester, byKey('detail_withdraw'));
      await tapVisible(tester, byKey('detail_withdraw_confirm'));

      expect(find.text('Sözleşmelerim'), findsOneWidget);
      expect(
        find.text('Sözleşme taslağa geri çekildi. Düzenlemek için dokunun.'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: card('contract_003'),
          matching: find.text('Taslak'),
        ),
        findsOneWidget,
      );

      // Taslak artık sihirbazda düzenlenebilir.
      await tapVisible(tester, card('contract_003'));
      expect(find.text('Sözleşme Detayı'), findsNothing);
      expect(byKey('wizard_step_title'), findsOneWidget);
    },
  );

  testWidgets('kiracı imzaladıktan sonra ev sahibinin imzasını bekler; aktif '
      'sözleşme kilitli görünür', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'mehmet.demir@example.com');

    await openContract(tester, 'contract_006');
    expect(
      find.text('Sözleşmeyi imzaladınız. Ev sahibinin imzası bekleniyor.'),
      findsOneWidget,
    );
    expect(byKey('detail_sign'), findsNothing);
    await scrollTo(tester, byKey('detail_signature_landlord'));
    expect(find.text('İmzalandı: 29.11.2026 18:20'), findsOneWidget);
    expect(byKey('signature_image_memory'), findsOneWidget);

    await goBack(tester);
    await tester.pumpAndSettle();
    await openContract(tester, 'contract_001');
    expect(byKey('detail_locked'), findsOneWidget);
    expect(byKey('detail_sign'), findsNothing);
  });
}
