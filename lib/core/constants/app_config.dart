/// Derleme zamanı ayarları.
class AppConfig {
  AppConfig._();

  /// `flutter run --dart-define=USE_MOCK=true` ile uygulama Firebase yerine
  /// sahte (mock) giriş ve sözleşme depolarıyla çalışır. Varsayılan `false`:
  /// normal `flutter run` gerçek Firebase'i kullanır.
  static const bool useMock = bool.fromEnvironment('USE_MOCK');
}
