import 'dart:convert';
import 'dart:typed_data';

/// Dekontun en büyük boyutu. Dekontlar Firestore'da base64 `data:` adresi
/// olarak tutulur (ekip kararı, 03.12.2026); base64 boyutu ~%33 büyüttüğü
/// için 700 KB, Firestore'un 1 MiB belge sınırının altında kalır.
const int maxReceiptBytes = 700 * 1024;

/// Kabul edilen dekont türleri.
enum ReceiptType {
  jpeg('image/jpeg', 'Fotoğraf'),
  png('image/png', 'Fotoğraf'),
  pdf('application/pdf', 'PDF');

  const ReceiptType(this.mimeType, this.label);

  final String mimeType;
  final String label;

  bool get isImage => this != ReceiptType.pdf;

  static ReceiptType? fromMimeType(String mimeType) {
    for (final ReceiptType type in values) {
      if (type.mimeType == mimeType) return type;
    }
    return null;
  }
}

/// Dekont hatası. [message] kullanıcıya gösterilebilecek Türkçe bir metindir.
class ReceiptException implements Exception {
  const ReceiptException(this.message);

  final String message;

  @override
  String toString() => 'ReceiptException: $message';
}

const String receiptTooLargeMessage =
    'Dekont çok büyük (en fazla 700 KB olabilir). Fotoğrafı daha yakından '
    'çekin veya bankanızın PDF dekontunu yükleyin.';
const String receiptInvalidMessage =
    'Dekont okunamadı. Lütfen JPEG/PNG fotoğraf veya PDF yükleyin.';

/// Dosyanın gerçekten JPEG, PNG veya PDF olduğunu ilk baytlarından anlar
/// (uzantıya güvenilmez).
ReceiptType? detectReceiptType(Uint8List bytes) {
  bool startsWith(List<int> magic) {
    if (bytes.length < magic.length) return false;
    for (int i = 0; i < magic.length; i++) {
      if (bytes[i] != magic[i]) return false;
    }
    return true;
  }

  if (startsWith(const [0xFF, 0xD8, 0xFF])) return ReceiptType.jpeg;
  if (startsWith(const [0x89, 0x50, 0x4E, 0x47])) return ReceiptType.png;
  // PDF dosyaları "%PDF" ile başlar.
  if (startsWith(const [0x25, 0x50, 0x44, 0x46])) return ReceiptType.pdf;
  return null;
}

/// Dekontu doğrular ve `data:<tür>;base64,...` adresine çevirir. Geçersiz
/// veya çok büyükse [ReceiptException] fırlatır.
String encodeReceipt(Uint8List bytes) {
  final ReceiptType? type = detectReceiptType(bytes);
  if (type == null) throw const ReceiptException(receiptInvalidMessage);
  if (bytes.length > maxReceiptBytes) {
    throw const ReceiptException(receiptTooLargeMessage);
  }
  return 'data:${type.mimeType};base64,${base64Encode(bytes)}';
}

/// Çözülmüş dekont: tür ve baytlar.
class DecodedReceipt {
  const DecodedReceipt(this.type, this.bytes);

  final ReceiptType type;
  final Uint8List bytes;
}

/// `data:` adresini çözer; desteklenmeyen veya bozuk adreste `null` döner.
DecodedReceipt? decodeReceipt(String? url) {
  if (url == null || !url.startsWith('data:')) return null;
  final int separator = url.indexOf(';base64,');
  if (separator == -1) return null;
  final ReceiptType? type = ReceiptType.fromMimeType(
    url.substring(5, separator),
  );
  if (type == null) return null;
  try {
    return DecodedReceipt(type, base64Decode(url.substring(separator + 8)));
  } catch (_) {
    return null;
  }
}
