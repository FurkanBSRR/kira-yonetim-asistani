import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../contracts/presentation/contracts_home_screen.dart';
import '../domain/app_user.dart';
import '../providers/auth_providers.dart';
import 'login_screen.dart';
import 'role_selection_screen.dart';

/// Oturum durumu akışını dinler: kullanıcı yoksa giriş ekranını, henüz rol
/// seçmediyse rol seçim ekranını, aksi halde ana ekranı gösterir.
/// Giriş/çıkış/rol seçimi sonrası manuel yönlendirme gerekmez.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<AppUser?> authState = ref.watch(authStateChangesProvider);

    return authState.when(
      data: (user) {
        if (user == null) return const LoginScreen();
        if (user.needsRoleSelection) return RoleSelectionScreen(user: user);
        return ContractsHomeScreen(user: user);
      },
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stackTrace) => const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Oturum bilgisi alınamadı. Lütfen uygulamayı yeniden başlatın.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
