import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rental_contract_app/core/services/mock_signature_store.dart';
import 'package:rental_contract_app/features/auth/data/mock_auth_repository.dart';
import 'package:rental_contract_app/features/auth/providers/active_role_provider.dart';
import 'package:rental_contract_app/features/auth/providers/auth_providers.dart';
import 'package:rental_contract_app/features/contracts/data/mock_contract_repository.dart';
import 'package:rental_contract_app/features/contracts/providers/contract_providers.dart';
import 'package:rental_contract_app/main.dart';

/// Uygulamayı gecikmesiz sahte depolarla ve boş cihaz ayarlarıyla başlatır.
///
/// Ekran boyutu küçük bir telefona (360×780 dp) ayarlanır; böylece dar
/// ekranlarda taşma (overflow) hatası olursa testler başarısız olur.
Future<void> pumpApp(WidgetTester tester) async {
  tester.view.devicePixelRatio = 3.0;
  tester.view.physicalSize = const Size(1080, 2340);
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({});
  final SharedPreferences preferences = await SharedPreferences.getInstance();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        authRepositoryProvider.overrideWith((ref) {
          final repository = MockAuthRepository(delay: Duration.zero);
          ref.onDispose(repository.dispose);
          return repository;
        }),
        contractRepositoryProvider.overrideWith((ref) {
          final repository = MockContractRepository(delay: Duration.zero);
          ref.onDispose(repository.dispose);
          return repository;
        }),
        signatureStoreProvider.overrideWithValue(
          MockSignatureStore(delay: Duration.zero),
        ),
      ],
      child: const RentalContractApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Öğeyi görünür alana kaydırır ve dokunur.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Demo hesabıyla giriş yapar.
Future<void> signInAs(WidgetTester tester, String email) async {
  await tester.enterText(find.byKey(const Key('login_email')), email);
  await tester.enterText(
    find.byKey(const Key('login_password')),
    MockAuthRepository.demoPassword,
  );
  await tapVisible(tester, find.byKey(const Key('login_submit')));
}
