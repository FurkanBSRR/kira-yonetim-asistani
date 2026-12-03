import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('aktif sözleşmeden hesaplayıcı kira ve artış tarihiyle açılır', (
    tester,
  ) async {
    await pumpApp(tester);
    await signInAs(tester, 'mehmet.demir@example.com');

    // contract_001: aylık kira 25.000 ₺, başlangıç 01.03.2026.
    await tapVisible(tester, find.byKey(const ValueKey('contract_001')));
    await tester.scrollUntilVisible(
      find.byKey(const Key('detail_calculator')),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('detail_list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tapVisible(tester, find.byKey(const Key('detail_calculator')));

    expect(find.text('Kira Zam Hesaplayıcısı'), findsOneWidget);
    expect(find.text('25.000'), findsOneWidget);
    expect(find.text('Bir sonraki artış tarihi'), findsOneWidget);

    // Ayrı "Hesapla" butonu yok; sonuç yazdıkça hesaplanır.
    expect(find.text('Hesapla'), findsNothing);
    expect(find.byKey(const Key('calc_result')), findsNothing);
    await tester.enterText(find.byKey(const Key('calc_cpi')), '40');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('calc_result')), findsOneWidget);
    expect(find.text('35.000 ₺'), findsOneWidget);
  });

  testWidgets('ana ekrandaki ikonla hesaplayıcı açılır', (tester) async {
    await pumpApp(tester);
    await signInAs(tester, 'ahmet.yilmaz@example.com');
    await tapVisible(tester, find.byKey(const Key('home_calculator')));
    expect(find.text('Kira Zam Hesaplayıcısı'), findsOneWidget);
  });
}
