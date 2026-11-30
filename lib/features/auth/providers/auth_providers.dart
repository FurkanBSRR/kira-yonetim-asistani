import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_config.dart';
import '../data/auth_repository.dart';
import '../data/firebase_auth_repository.dart';
import '../data/mock_auth_repository.dart';
import '../domain/app_user.dart';

/// Uygulamanın kullandığı kimlik doğrulama deposu: varsayılan Firebase,
/// `--dart-define=USE_MOCK=true` ile sahte (mock) depo.
///
/// Testlerde `MockAuthRepository` ile değiştirilir (bkz.
/// `test/helpers/test_app.dart`); ekranlar hangi deponun kullanıldığını
/// bilmez.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (ref.watch(appUseMockProvider)) {
    final MockAuthRepository repository = MockAuthRepository();
    ref.onDispose(repository.dispose);
    return repository;
  }
  final FirebaseAuthRepository repository = FirebaseAuthRepository();
  ref.onDispose(repository.dispose);
  return repository;
});

/// Oturum durumu akışı. [AuthGate] bunu dinleyerek giriş ekranı ile ana ekran
/// arasında geçiş yapar.
final authStateChangesProvider = StreamProvider<AppUser?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

/// Giriş / kayıt / çıkış işlemlerinin yükleniyor ve hata durumunu tutar.
final authControllerProvider = AsyncNotifierProvider<AuthController, void>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  Future<void> signIn({required String email, required String password}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await _repository.signIn(email: email, password: password);
    });
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    required String tcNo,
    required String phone,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await _repository.register(
        fullName: fullName,
        email: email,
        password: password,
        tcNo: tcNo,
        phone: phone,
      );
    });
  }

  /// Oturumdaki kullanıcıya rol ekler (ilk girişte rol seçimi veya
  /// sonradan "… olarak da kullan").
  Future<void> addRoles(Set<UserRole> roles) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await _repository.addRoles(roles);
    });
  }

  Future<void> signOut() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.signOut);
  }
}

/// Hata nesnesini kullanıcıya gösterilecek Türkçe mesaja çevirir.
String authErrorMessage(Object? error) {
  if (error is AuthException) return error.message;
  return 'Beklenmeyen bir hata oluştu. Lütfen tekrar deneyin.';
}
