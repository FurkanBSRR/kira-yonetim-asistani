import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Derleme zamanı ayarları.
class AppConfig {
  AppConfig._();

  /// `flutter run --dart-define=USE_MOCK=true` ile uygulama Firebase yerine
  /// sahte (mock) giriş ve sözleşme depolarıyla çalışır. Varsayılan `false`:
  /// normal `flutter run` gerçek Firebase'i kullanır.
  static const bool useMock = bool.fromEnvironment('USE_MOCK');
}

/// Uygulama mock (demo) modunda mı? Ekranlar ve depolar bu provider'ı
/// okur; testlerde iki mod da denenebilsin diye `overrideWithValue` ile
/// değiştirilebilir. (Firebase'in başlatılıp başlatılmayacağına `main()`
/// doğrudan [AppConfig.useMock] ile karar verir.)
final appUseMockProvider = Provider<bool>((ref) => AppConfig.useMock);
