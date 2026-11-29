import '../domain/app_user.dart';

/// Kimlik doğrulama işlemlerinin soyut arayüzü.
///
/// Arayüz katmanı yalnızca bu sınıfı tanır. Şu an [MockAuthRepository]
/// kullanılıyor; Firebase'e geçildiğinde aynı arayüzü uygulayan bir
/// `FirebaseAuthRepository` yazılıp provider'da değiştirilecek.
abstract class AuthRepository {
  /// Oturum durumundaki değişiklikleri yayınlar. Firebase'deki gibi, dinlemeye
  /// başlandığı anda mevcut kullanıcıyı (veya `null`) hemen gönderir.
  Stream<AppUser?> authStateChanges();

  /// Şu anda oturum açmış kullanıcı; oturum yoksa `null`.
  AppUser? get currentUser;

  /// E-posta ve şifreyle giriş yapar. Başarısız olursa [AuthException] fırlatır.
  Future<AppUser> signIn({required String email, required String password});

  /// Yeni hesap oluşturur ve kullanıcıyı otomatik olarak oturum açmış duruma
  /// getirir (Firebase davranışı). Hesap rolsüz açılır; roller giriş
  /// sonrasında [addRoles] ile seçilir. Başarısız olursa [AuthException]
  /// fırlatır.
  Future<AppUser> register({
    required String fullName,
    required String email,
    required String password,
    required String tcNo,
    required String phone,
  });

  /// Oturumdaki kullanıcıya rol ekler (var olanlar korunur; roller
  /// kaldırılamaz) ve güncel kullanıcıyı döndürür. Oturum durumu akışı da
  /// güncel kullanıcıyı yayınlar.
  Future<AppUser> addRoles(Set<UserRole> roles);

  /// Oturumu kapatır.
  Future<void> signOut();
}

/// Kimlik doğrulama hatası. [message] doğrudan kullanıcıya gösterilebilecek
/// Türkçe bir metindir.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => 'AuthException: $message';
}
