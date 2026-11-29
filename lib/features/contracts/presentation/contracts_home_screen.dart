import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/domain/app_user.dart';
import '../../auth/providers/auth_providers.dart';

/// Geçici ana ekran. Sözleşme listesi bir sonraki mikro görevde buraya
/// eklenecek.
class ContractsHomeScreen extends ConsumerWidget {
  const ContractsHomeScreen({super.key, required this.user});

  final AppUser user;

  String get _initials {
    final List<String> parts = user.fullName.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((p) => p.isEmpty ? '' : p[0]).join();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AsyncValue<void>>(authControllerProvider, (previous, next) {
      if (next.isLoading || !next.hasError) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(authErrorMessage(next.error))));
    });

    final bool isLoading = ref.watch(authControllerProvider).isLoading;
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sözleşmelerim'),
        actions: [
          IconButton(
            key: const Key('home_sign_out'),
            tooltip: 'Çıkış Yap',
            icon: const Icon(Icons.logout),
            onPressed: isLoading
                ? null
                : () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: theme.colorScheme.secondary,
                    foregroundColor: theme.colorScheme.onSecondary,
                    child: Text(_initials, style: theme.textTheme.titleMedium),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.fullName, style: theme.textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(user.email, style: theme.textTheme.bodySmall),
                        Text(user.phone, style: theme.textTheme.bodySmall),
                        const SizedBox(height: 8),
                        Chip(
                          avatar: Icon(
                            user.isLandlord
                                ? Icons.home_work_outlined
                                : Icons.person_outline,
                            size: 18,
                          ),
                          label: Text(user.role.label),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.description_outlined),
              title: Text('Sözleşmeleriniz yakında burada'),
              subtitle: Text(
                'Sözleşme listesi bir sonraki adımda bu ekrana eklenecek.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
