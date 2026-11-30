import 'dart:typed_data';

/// İmzayı atan taraf. `value` dosya/alan adlarında kullanılır.
enum SignatureSigner {
  tenant('tenant'),
  landlord('landlord');

  const SignatureSigner(this.value);

  final String value;
}

/// İmza PNG'sinin izin verilen en büyük boyutu. İmzalar ileride Firestore'da
/// base64 olarak tutulabileceği için küçük tutulur (belge sınırı 1 MiB).
const int maxSignatureBytes = 50 * 1024;

const String signatureTooLargeMessage =
    'İmza dosyası çok büyük (en fazla 50 KB olabilir). Lütfen imzayı '
    'temizleyip daha sade bir şekilde tekrar atın.';

const String signatureInvalidMessage =
    'İmza dosyası geçersiz. Lütfen imzayı temizleyip tekrar atın.';

/// İmza kaydetme hatası. [message] kullanıcıya gösterilebilecek Türkçe
/// bir metindir.
class SignatureStoreException implements Exception {
  const SignatureStoreException(this.message);

  final String message;

  @override
  String toString() => 'SignatureStoreException: $message';
}

/// İmza resimlerini saklayan soyut arayüz.
///
/// Döndürülen adres sözleşmenin `tenantSignUrl` / `landlordSignUrl`
/// alanına yazılır. İmzaların Firestore'da base64 `data:` adresi olarak mı
/// yoksa Firebase Storage'da mı tutulacağına Faz 2'nin Firebase adımında
/// karar verilecek; ekranlar yalnızca bu arayüzü bilir. İmzayı gösteren kod
/// (`SignatureImage`) her iki adres türünü de destekler.
abstract class SignatureStore {
  /// [pngBytes] PNG imzasını saklar ve gösterilebilir adresini döndürür.
  /// Hata olursa [SignatureStoreException] fırlatır.
  Future<String> saveSignature({
    required String contractId,
    required SignatureSigner signer,
    required Uint8List pngBytes,
  });
}

/// Ortak doğrulama: PNG imzası ve [maxSignatureBytes] sınırı. Her
/// [SignatureStore] uygulaması kaydetmeden önce çağırır.
void checkSignaturePng(Uint8List pngBytes) {
  const List<int> pngMagic = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  if (pngBytes.length < pngMagic.length) {
    throw const SignatureStoreException(signatureInvalidMessage);
  }
  for (int i = 0; i < pngMagic.length; i++) {
    if (pngBytes[i] != pngMagic[i]) {
      throw const SignatureStoreException(signatureInvalidMessage);
    }
  }
  if (pngBytes.length > maxSignatureBytes) {
    throw const SignatureStoreException(signatureTooLargeMessage);
  }
}
