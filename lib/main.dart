import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'core/constants/mock_data.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Tarih ve para birimi biçimlendirmeleri için Türkçe yerel ayarlar.
  Intl.defaultLocale = 'tr_TR';
  await initializeDateFormatting('tr_TR');

  runApp(const ProviderScope(child: RentalContractApp()));
}

class RentalContractApp extends StatelessWidget {
  const RentalContractApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kira Asistanı',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: const _PlaceholderHomeScreen(),
    );
  }
}

/// Geçici karşılama ekranı. Faz 1'de giriş/rol seçimi ekranlarıyla
/// değiştirilecek.
class _PlaceholderHomeScreen extends StatelessWidget {
  const _PlaceholderHomeScreen();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Kira Asistanı')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SizedBox(height: 32),
            Icon(
              Icons.home_work_outlined,
              size: 72,
              color: colorScheme.secondary,
            ),
            const SizedBox(height: 16),
            Text(
              'Dijital Kira Sözleşmesi ve Yönetim Asistanı',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Temel iskelet hazır. Örnek veride '
              '${MockData.contracts.length} sözleşme ve '
              '${MockData.users.length} kullanıcı bulunuyor.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
