import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rental_contract_app/core/utils/formatters.dart';
import 'package:rental_contract_app/features/calculator/domain/rent_increase.dart';
import 'package:rental_contract_app/features/calculator/presentation/rent_calculator_screen.dart';

Widget _buildScreen({double? initialRent, DateTime? contractStartDate}) {
  return MaterialApp(
    home: RentCalculatorScreen(
      initialRent: initialRent,
      contractStartDate: contractStartDate,
    ),
  );
}

void main() {
  testWidgets(
    'başlangıçta zorunlu bilgi kartını gösterir, sonuç kartını gizler',
    (tester) async {
      await tester.pumpWidget(_buildScreen());

      expect(find.byKey(const Key('calc_rent')), findsOneWidget);
      expect(find.byKey(const Key('calc_cpi')), findsOneWidget);
      expect(find.byKey(const Key('calc_desired')), findsOneWidget);
      expect(find.byKey(const Key('calc_result')), findsNothing);
      expect(find.text(RentCalculatorScreen.legalInfoText), findsOneWidget);
      expect(find.text('Bir sonraki artış tarihi'), findsNothing);
    },
  );

  testWidgets(
    'form doldurulunca yeni aylık kira, artış ve yıllık kira görünür',
    (tester) async {
      await tester.pumpWidget(_buildScreen());

      await tester.enterText(find.byKey(const Key('calc_rent')), '20000');
      await tester.enterText(find.byKey(const Key('calc_cpi')), '50');
      await tester.pumpAndSettle();

      final Finder resultCard = find.byKey(const Key('calc_result'));
      expect(resultCard, findsOneWidget);
      expect(
        find.descendant(
          of: resultCard,
          matching: find.text(Formatters.currency(30000)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: resultCard,
          matching: find.text(Formatters.currency(10000)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: resultCard,
          matching: find.text(Formatters.currency(360000)),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    },
  );

  testWidgets(
    'istenen oran TÜFE sınırını aşınca yasal sınırda tutar ve uyarı gösterir',
    (tester) async {
      await tester.pumpWidget(_buildScreen());

      await tester.enterText(find.byKey(const Key('calc_rent')), '20000');
      await tester.enterText(find.byKey(const Key('calc_cpi')), '50');
      await tester.enterText(find.byKey(const Key('calc_desired')), '80');
      await tester.pumpAndSettle();

      final Finder resultCard = find.byKey(const Key('calc_result'));
      expect(resultCard, findsOneWidget);

      // Sonuç yasal üst sınır (%50) ile sınırlandırılmalı: 30.000 ₺.
      expect(
        find.descendant(
          of: resultCard,
          matching: find.text(Formatters.currency(30000)),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      expect(find.textContaining('aşıyor'), findsOneWidget);
    },
  );

  testWidgets(
    'initialRent ve contractStartDate verildiğinde alanları ve sonraki artış tarihini gösterir',
    (tester) async {
      tester.view.devicePixelRatio = 3.0;
      tester.view.physicalSize = const Size(1080, 2340);
      addTearDown(tester.view.reset);

      final DateTime startDate = DateTime(2026, 3, 1);
      final DateTime expectedNext = RentIncreaseCalculator.nextIncreaseDate(
        startDate,
      );

      await tester.pumpWidget(
        _buildScreen(initialRent: 25000, contractStartDate: startDate),
      );

      expect(find.text('Bir sonraki artış tarihi'), findsOneWidget);
      expect(find.text(Formatters.date(expectedNext)), findsOneWidget);

      await tester.enterText(find.byKey(const Key('calc_cpi')), '40');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('calc_result')), findsOneWidget);
      expect(find.text(Formatters.currency(35000)), findsOneWidget);
    },
  );

  testWidgets(
    'istenen oran TÜFE sınırının altındaysa uyarı göstermeden istenen oranı uygular',
    (tester) async {
      await tester.pumpWidget(_buildScreen());

      await tester.enterText(find.byKey(const Key('calc_rent')), '20000');
      await tester.enterText(find.byKey(const Key('calc_cpi')), '50');
      await tester.enterText(find.byKey(const Key('calc_desired')), '25');
      await tester.pumpAndSettle();

      final Finder resultCard = find.byKey(const Key('calc_result'));
      expect(resultCard, findsOneWidget);
      expect(
        find.descendant(
          of: resultCard,
          matching: find.text(Formatters.currency(25000)),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    },
  );
}
