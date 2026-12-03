import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rental_contract_app/core/constants/app_config.dart';
import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/core/services/mock_signature_store.dart';
import 'package:rental_contract_app/features/auth/data/mock_auth_repository.dart';
import 'package:rental_contract_app/features/auth/providers/active_role_provider.dart';
import 'package:rental_contract_app/features/auth/providers/auth_providers.dart';
import 'package:rental_contract_app/features/contracts/data/mock_contract_repository.dart';
import 'package:rental_contract_app/features/contracts/data/mock_eviction_repository.dart';
import 'package:rental_contract_app/features/contracts/providers/contract_providers.dart';
import 'package:rental_contract_app/features/contracts/providers/eviction_providers.dart';
import 'package:rental_contract_app/core/services/notification_service.dart';
import 'package:rental_contract_app/features/contracts/domain/contract_reminders.dart';
import 'package:rental_contract_app/features/contracts/providers/reminder_providers.dart';
import 'package:rental_contract_app/features/payments/data/mock_payment_repository.dart';
import 'package:rental_contract_app/features/payments/data/receipt_picker.dart';
import 'package:rental_contract_app/features/payments/providers/payment_providers.dart';
import 'package:rental_contract_app/main.dart';

/// Uygulamayı gecikmesiz sahte depolarla ve boş cihaz ayarlarıyla başlatır.
///
/// Ekran boyutu küçük bir telefona (360×780 dp) ayarlanır; böylece dar
/// ekranlarda taşma (overflow) hatası olursa testler başarısız olur.
///
/// [useMock]: uygulamanın `--dart-define=USE_MOCK=true` ile açılmış gibi
/// davranması (demo hesap kartı ve "Demo modu" şeridi). Depolar her iki
/// durumda da sahte depolardır.
Future<void> pumpApp(
  WidgetTester tester, {
  bool useMock = false,
  bool showPresentationAccounts = true,
  FakeReminderNotifier? notifier,
}) async {
  tester.view.devicePixelRatio = 3.0;
  tester.view.physicalSize = const Size(1080, 2340);
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({});
  final SharedPreferences preferences = await SharedPreferences.getInstance();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        appUseMockProvider.overrideWithValue(useMock),
        showPresentationAccountsProvider.overrideWithValue(
          showPresentationAccounts,
        ),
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
        evictionRepositoryProvider.overrideWith((ref) {
          final repository = MockEvictionRepository(delay: Duration.zero);
          ref.onDispose(repository.dispose);
          return repository;
        }),
        paymentRepositoryProvider.overrideWith((ref) {
          final repository = MockPaymentRepository(delay: Duration.zero);
          ref.onDispose(repository.dispose);
          return repository;
        }),
        receiptPickerProvider.overrideWithValue(FakeReceiptPicker()),
        reminderNotifierProvider.overrideWithValue(
          notifier ?? FakeReminderNotifier(),
        ),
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

/// Testlerde kamera / dosya penceresi açılamaz: her seçimde örnek bir PNG
/// dekont döndürür. [nextBytes] verilirse bir sonraki seçimde onu döndürür.
class FakeReceiptPicker implements ReceiptPicker {
  Uint8List? nextBytes;
  final List<ReceiptSource> picked = [];

  static final Uint8List samplePng = base64Decode(
    MockData.sampleTenantSignatureDataUrl.split(',').last,
  );

  @override
  Future<Uint8List?> pick(ReceiptSource source) async {
    picked.add(source);
    final Uint8List bytes = nextBytes ?? samplePng;
    nextBytes = null;
    return bytes;
  }
}

/// Testlerde gerçek bildirim planlanmaz; planlanan listeleri kaydeder.
class FakeReminderNotifier implements ReminderNotifier {
  final List<List<ScheduledReminder>> syncs = [];

  @override
  Future<void> sync(List<ScheduledReminder> reminders) async {
    syncs.add(reminders);
  }
}
