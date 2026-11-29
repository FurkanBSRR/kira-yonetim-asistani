import 'dart:async';

import '../../../core/constants/mock_data.dart';
import '../../../core/utils/validators.dart';
import '../domain/app_user.dart';
import 'auth_repository.dart';

/// [MockData.users] ile bellekte çalışan sahte kimlik doğrulama deposu.
///
/// Uygulama yeniden başlatıldığında yeni kayıtlar kaybolur.
class MockAuthRepository implements AuthRepository {
  MockAuthRepository({this.delay = const Duration(milliseconds: 800)}) {
    for (final Map<String, dynamic> map in MockData.users) {
      final AppUser user = AppUser.fromMap(map['id'] as String, map);
      _users.add(user);
      _passwords[_normalizeEmail(user.email)] = demoPassword;
    }
  }

  /// Örnek (mock) kullanıcıların tamamı için ortak demo şifresi.
  static const String demoPassword = 'Kira123!';

  /// Ağ gecikmesini taklit eder. Testlerde `Duration.zero` verilir.
  final Duration delay;

  final List<AppUser> _users = [];

  /// E-posta → şifre eşlemesi. Şifreler [AppUser] modelinden bilinçli olarak
  /// ayrı tutulur; Firebase'de de şifreyi yalnızca Firebase Auth bilir.
  final Map<String, String> _passwords = {};

  final StreamController<AppUser?> _authStateController =
      StreamController<AppUser?>.broadcast();

  AppUser? _currentUser;

  @override
  AppUser? get currentUser => _currentUser;

  @override
  Stream<AppUser?> authStateChanges() {
    late final StreamController<AppUser?> controller;
    StreamSubscription<AppUser?>? subscription;

    controller = StreamController<AppUser?>(
      onListen: () {
        // Firebase gibi: dinleyiciye önce mevcut durumu gönder, sonra
        // değişiklikleri aktar. Abonelik eşzamanlı yapıldığı için arada
        // gerçekleşen bir değişiklik kaçmaz.
        controller.add(_currentUser);
        subscription = _authStateController.stream.listen(
          controller.add,
          onDone: controller.close,
        );
      },
      onCancel: () => subscription?.cancel(),
    );

    return controller.stream;
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(delay);

    final String normalizedEmail = _normalizeEmail(email);
    final AppUser? user = _findByEmail(normalizedEmail);

    // Firebase'in güncel davranışı gibi, hesabın var olup olmadığını ele
    // vermemek için iki durumda da aynı mesaj gösterilir.
    if (user == null || _passwords[normalizedEmail] != password) {
      throw const AuthException('E-posta adresi veya şifre hatalı.');
    }

    _setCurrentUser(user);
    return user;
  }

  @override
  Future<AppUser> register({
    required String fullName,
    required String email,
    required String password,
    required String tcNo,
    required String phone,
  }) async {
    await Future<void>.delayed(delay);

    final String normalizedEmail = _normalizeEmail(email);

    if (password.length < Validators.minPasswordLength) {
      throw const AuthException(
        'Şifre en az ${Validators.minPasswordLength} karakter olmalıdır.',
      );
    }
    if (_findByEmail(normalizedEmail) != null) {
      throw const AuthException(
        'Bu e-posta adresi başka bir hesap tarafından kullanılıyor.',
      );
    }
    if (_users.any((u) => u.tcNo == tcNo)) {
      throw const AuthException(
        'Bu TC kimlik numarasıyla kayıtlı bir hesap zaten var.',
      );
    }

    final AppUser user = AppUser(
      id: 'user_${DateTime.now().microsecondsSinceEpoch}',
      fullName: fullName.trim(),
      email: normalizedEmail,
      tcNo: tcNo,
      phone: phone,
      createdAt: DateTime.now(),
    );

    _users.add(user);
    _passwords[normalizedEmail] = password;
    _setCurrentUser(user);
    return user;
  }

  @override
  Future<AppUser> addRoles(Set<UserRole> roles) async {
    await Future<void>.delayed(delay);

    final AppUser? current = _currentUser;
    if (current == null) {
      throw const AuthException(
        'Oturumunuz kapalı. Lütfen tekrar giriş yapın.',
      );
    }
    if (roles.isEmpty) {
      throw const AuthException('Lütfen en az bir rol seçin.');
    }

    final AppUser updated = current.copyWith(
      roles: {...current.roles, ...roles},
    );
    final int index = _users.indexWhere((u) => u.id == current.id);
    if (index != -1) _users[index] = updated;
    _setCurrentUser(updated);
    return updated;
  }

  @override
  Future<void> signOut() async {
    await Future<void>.delayed(delay ~/ 2);
    _setCurrentUser(null);
  }

  /// Provider kapatıldığında akışı serbest bırakır.
  void dispose() {
    _authStateController.close();
  }

  void _setCurrentUser(AppUser? user) {
    _currentUser = user;
    if (!_authStateController.isClosed) _authStateController.add(user);
  }

  AppUser? _findByEmail(String normalizedEmail) {
    for (final AppUser user in _users) {
      if (_normalizeEmail(user.email) == normalizedEmail) return user;
    }
    return null;
  }

  static String _normalizeEmail(String email) => email.trim().toLowerCase();
}
