import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_user.dart';
import 'auth_providers.dart';

/// Cihazda saklanan basit ayarlar. `main.dart` içinde uygulama açılmadan
/// önce yüklenip override edilir (testlerde de `test_app.dart` içinde).
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider main.dart içinde override edilmelidir.',
  );
});

/// Ana ekranda hangi rolün görünümünün açık olduğu (Ev Sahibi / Kiracı).
///
/// - Oturum yoksa veya kullanıcı henüz rol seçmediyse `null`.
/// - Tek rolü varsa her zaman o rol.
/// - İki rolü varsa bu cihazda en son seçilen görünüm (yoksa Ev Sahibi).
final activeRoleProvider = NotifierProvider<ActiveRoleController, UserRole?>(
  ActiveRoleController.new,
);

class ActiveRoleController extends Notifier<UserRole?> {
  @override
  UserRole? build() {
    final AppUser? user = ref.watch(
      authStateChangesProvider.select((auth) => auth.value),
    );
    if (user == null || user.needsRoleSelection) return null;
    if (!user.hasBothRoles) return user.sortedRoles.single;

    final String? saved = ref
        .read(sharedPreferencesProvider)
        .getString(_storageKey(user.id));
    for (final UserRole role in UserRole.values) {
      if (role.value == saved) return role;
    }
    return UserRole.landlord;
  }

  /// Görünümü değiştirir ve bu kullanıcı için cihazda hatırlar.
  ///
  /// Rol yeni eklendiyse güncel kullanıcı oturum akışına henüz ulaşmamış
  /// olabilir; tercih yine de kaydedilir ve [build] onu okur. Kullanıcının
  /// sahip olmadığı bir rol [build] tarafından asla seçilmez.
  void select(UserRole role) {
    final AppUser? user = ref.read(authStateChangesProvider).value;
    if (user == null) return;
    ref
        .read(sharedPreferencesProvider)
        .setString(_storageKey(user.id), role.value);
    if (user.roles.contains(role)) state = role;
  }

  static String _storageKey(String userId) => 'activeRole_$userId';
}
