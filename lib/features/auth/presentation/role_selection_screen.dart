import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/app_user.dart';
import '../providers/auth_providers.dart';
import 'widgets/role_card.dart';

/// Henüz rol seçmemiş kullanıcıya (ilk giriş) gösterilir. Kullanıcı Ev
/// Sahibi, Kiracı veya ikisini birden seçer. Kayıt tamamlanınca [AuthGate]
/// otomatik olarak ana ekrana geçer.
class RoleSelectionScreen extends ConsumerStatefulWidget {
  const RoleSelectionScreen({super.key, required this.user});

  final AppUser user;

  @override
  ConsumerState<RoleSelectionScreen> createState() =>
      _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends ConsumerState<RoleSelectionScreen> {
  final Set<UserRole> _selected = {};

  void _toggle(UserRole role) {
    setState(() {
      _selected.contains(role) ? _selected.remove(role) : _selected.add(role);
    });
  }

  Future<void> _submit() {
    return ref
        .read(authControllerProvider.notifier)
        .addRoles(Set.of(_selected));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<void>>(authControllerProvider, (previous, next) {
      if (next.isLoading || !next.hasError) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(authErrorMessage(next.error))));
    });

    final ThemeData theme = Theme.of(context);
    final bool isLoading = ref.watch(authControllerProvider).isLoading;
    final String firstName = widget.user.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .first;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hesap Kurulumu'),
        actions: [
          IconButton(
            key: const Key('role_selection_sign_out'),
            tooltip: 'Çıkış Yap',
            icon: const Icon(Icons.logout),
            onPressed: isLoading
                ? null
                : () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Hoş geldiniz, $firstName',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Uygulamayı nasıl kullanacaksınız? İkisini birden '
                    'seçebilirsiniz.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                  for (final UserRole role in UserRole.values) ...[
                    RoleCard(
                      key: Key('role_${role.value}'),
                      role: role,
                      isSelected: _selected.contains(role),
                      onTap: isLoading ? null : () => _toggle(role),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    'Daha sonra menüden diğer rolü de ekleyebilirsiniz.',
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    key: const Key('role_selection_submit'),
                    onPressed: isLoading || _selected.isEmpty ? null : _submit,
                    child: isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Devam Et'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
