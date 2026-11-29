import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rental_contract_app/core/services/firebase_error_messages.dart';

void main() {
  test('hatalı giriş kodları tek bir Türkçe mesaja çevrilir', () {
    for (final String code in [
      'invalid-credential',
      'wrong-password',
      'user-not-found',
    ]) {
      expect(
        FirebaseErrorMessages.auth(FirebaseAuthException(code: code)),
        'E-posta adresi veya şifre hatalı.',
      );
    }
  });

  test('kayıtlı e-posta için anlaşılır mesaj verilir', () {
    expect(
      FirebaseErrorMessages.auth(
        FirebaseAuthException(code: 'email-already-in-use'),
      ),
      'Bu e-posta adresi başka bir hesap tarafından kullanılıyor.',
    );
  });

  test('bilinmeyen kodda İngilizce metin değil, Türkçe yedek mesaj döner', () {
    expect(
      FirebaseErrorMessages.auth(
        FirebaseAuthException(code: 'something-new', message: 'Raw English'),
        fallback: 'Yedek mesaj',
      ),
      'Yedek mesaj',
    );
  });

  test('Firestore yetki ve bağlantı hataları Türkçeleştirilir', () {
    expect(
      FirebaseErrorMessages.firestore(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      ),
      'Bu işlem için yetkiniz yok.',
    );
    expect(
      FirebaseErrorMessages.firestore(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      ),
      contains('İnternet bağlantısı'),
    );
  });
}
