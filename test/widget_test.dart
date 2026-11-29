import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/main.dart';

void main() {
  testWidgets('Uygulama açılır ve karşılama ekranını gösterir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: RentalContractApp()));

    expect(find.text('Kira Asistanı'), findsOneWidget);
    expect(
      find.text('Dijital Kira Sözleşmesi ve Yönetim Asistanı'),
      findsOneWidget,
    );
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
