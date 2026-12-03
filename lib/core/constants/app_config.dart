import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Derleme zamanı ayarları.
class AppConfig {
  AppConfig._();

  /// `flutter run --dart-define=USE_MOCK=true` ile uygulama Firebase yerine
  /// sahte (mock) giriş ve sözleşme depolarıyla çalışır. Varsayılan `false`:
  /// normal `flutter run` gerçek Firebase'i kullanır.
  static const bool useMock = bool.fromEnvironment('USE_MOCK');

  /// Gerçek Firebase modunda giriş ekranında "Sunum hesapları" kartı
  /// gösterilsin mi (sunumda hızlı giriş için; ekip kararı, 03.12.2026).
  /// Herkese dağıtılacak bir sürümde kapatmak için:
  /// `--dart-define=SHOW_DEMO_ACCOUNTS=false`.
  static const bool showPresentationAccounts = bool.fromEnvironment(
    'SHOW_DEMO_ACCOUNTS',
    defaultValue: true,
  );
}

/// Uygulama mock (demo) modunda mı? Ekranlar ve depolar bu provider'ı
/// okur; testlerde iki mod da denenebilsin diye `overrideWithValue` ile
/// değiştirilebilir. (Firebase'in başlatılıp başlatılmayacağına `main()`
/// doğrudan [AppConfig.useMock] ile karar verir.)
final appUseMockProvider = Provider<bool>((ref) => AppConfig.useMock);

/// Giriş ekranındaki "Sunum hesapları" kartı açık mı? Testlerde
/// `overrideWithValue` ile değiştirilebilir.
final showPresentationAccountsProvider = Provider<bool>(
  (ref) => AppConfig.showPresentationAccounts,
);
