import 'package:firebase_auth/firebase_auth.dart';

/// Firebase hata kodlarını kullanıcıya gösterilecek doğal Türkçe mesajlara
/// çevirir. Bilinmeyen kodlarda [fallback] döner; ham İngilizce hata metni
/// asla kullanıcıya gösterilmez.
abstract final class FirebaseErrorMessages {
  /// Firebase Authentication hataları.
  static String auth(
    FirebaseAuthException error, {
    String fallback = 'İşlem tamamlanamadı. Lütfen tekrar deneyin.',
  }) {
    switch (error.code) {
      // Firebase, e-posta numaralandırma koruması açıkken hatalı şifre ve
      // olmayan hesap için tek kod (`invalid-credential`) döndürür.
      case 'invalid-credential':
      case 'invalid-login-credentials':
      case 'wrong-password':
      case 'user-not-found':
        return 'E-posta adresi veya şifre hatalı.';
      case 'invalid-email':
        return 'Geçerli bir e-posta adresi girin.';
      case 'email-already-in-use':
        return 'Bu e-posta adresi başka bir hesap tarafından kullanılıyor.';
      case 'weak-password':
        return 'Şifre çok zayıf. En az 6 karakterden oluşan daha güçlü bir '
            'şifre seçin.';
      case 'user-disabled':
        return 'Bu hesap devre dışı bırakılmış.';
      case 'too-many-requests':
        return 'Çok fazla deneme yapıldı. Lütfen birkaç dakika sonra tekrar '
            'deneyin.';
      case 'operation-not-allowed':
        return 'E-posta ile giriş şu anda kapalı. Lütfen daha sonra tekrar '
            'deneyin.';
      case 'network-request-failed':
        return _network;
      case 'requires-recent-login':
        return 'Güvenliğiniz için lütfen çıkış yapıp tekrar giriş yapın.';
      default:
        return fallback;
    }
  }

  /// Cloud Firestore (ve diğer Firebase servisleri) hataları.
  static String firestore(
    FirebaseException error, {
    String fallback = 'İşlem tamamlanamadı. Lütfen tekrar deneyin.',
  }) {
    switch (error.code) {
      case 'permission-denied':
        return 'Bu işlem için yetkiniz yok.';
      case 'unavailable':
      case 'deadline-exceeded':
        return _network;
      case 'not-found':
        return 'Kayıt bulunamadı. Silinmiş olabilir.';
      case 'already-exists':
        return 'Bu kayıt zaten mevcut.';
      case 'unauthenticated':
        return 'Oturumunuzun süresi dolmuş. Lütfen tekrar giriş yapın.';
      case 'resource-exhausted':
        return 'Sunucu şu anda yoğun. Lütfen biraz sonra tekrar deneyin.';
      default:
        return fallback;
    }
  }

  static const String _network =
      'İnternet bağlantısı kurulamadı. Bağlantınızı kontrol edip tekrar '
      'deneyin.';
}
