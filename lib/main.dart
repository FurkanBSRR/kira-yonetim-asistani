import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/constants/app_config.dart';
import 'core/theme/app_theme.dart';
import 'firebase_options.dart';
import 'core/widgets/demo_mode_banner.dart';
import 'features/auth/presentation/auth_gate.dart';
import 'features/auth/providers/active_role_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase (Auth + Firestore) bağlantısı. Ayarlar `flutterfire configure`
  // ile üretilen firebase_options.dart dosyasından gelir. Mock modda
  // (`--dart-define=USE_MOCK=true`) Firebase hiç kullanılmaz.
  if (!AppConfig.useMock) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }

  // Tarih ve para birimi biçimlendirmeleri için Türkçe yerel ayarlar.
  Intl.defaultLocale = 'tr_TR';
  await initializeDateFormatting('tr_TR');

  // Cihazda saklanan ayarlar (ör. son kullanılan Ev Sahibi/Kiracı görünümü).
  final SharedPreferences preferences = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: const RentalContractApp(),
    ),
  );
}

class RentalContractApp extends ConsumerWidget {
  const RentalContractApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool useMock = ref.watch(appUseMockProvider);

    return MaterialApp(
      title: 'Kira Asistanı',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      // Tarih seçici ve diğer Material bileşenleri Türkçe görünsün.
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Mock modda tüm ekranların sol alt köşesinde "Demo modu" şeridi.
      builder: useMock
          ? (context, child) => DemoModeBanner(child: child!)
          : null,
      home: const AuthGate(),
    );
  }
}
