import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/features/auth/data/mock_auth_repository.dart';

import '../../helpers/test_app.dart';

Finder byKey(String key) => find.byKey(Key(key));

void main() {
  testWidgets('mock modda demo hesap kartı ve "Demo modu" şeridi görünür', (
    tester,
  ) async {
    await pumpApp(tester, useMock: true);

    expect(byKey('demo_mode_banner'), findsOneWidget);
    await tester.ensureVisible(byKey('login_demo_accounts'));
    expect(
      find.textContaining('Şifre: ${MockAuthRepository.demoPassword}'),
      findsOneWidget,
    );
    for (final user in MockData.users) {
      expect(find.text(user['fullName'] as String), findsOneWidget);
    }
    // İki rollü kullanıcı rollerin ikisiyle de listelenir.
    expect(
      find.text('Ev Sahibi + Kiracı • ahmet.yilmaz@example.com'),
      findsOneWidget,
    );
  });

  testWidgets('demo hesaba dokununca bilgiler dolar ve giriş yapılır', (
    tester,
  ) async {
    await pumpApp(tester, useMock: true);

    await tapVisible(tester, byKey('login_demo_emre.ozturk@example.com'));
    final email = tester.widget<EditableText>(
      find.descendant(
        of: byKey('login_email'),
        matching: find.byType(EditableText),
      ),
    );
    expect(email.controller.text, 'emre.ozturk@example.com');

    await tapVisible(tester, byKey('login_submit'));
    expect(find.text('Sözleşmelerim'), findsOneWidget);
    // Şerit giriş sonrasında da (tüm ekranlarda) görünür.
    expect(byKey('demo_mode_banner'), findsOneWidget);
  });

  testWidgets('Firebase modunda demo kartı ve şerit görünmez', (tester) async {
    await pumpApp(tester);

    expect(byKey('login_demo_accounts'), findsNothing);
    expect(byKey('demo_mode_banner'), findsNothing);
    expect(byKey('login_submit'), findsOneWidget);
  });
}
