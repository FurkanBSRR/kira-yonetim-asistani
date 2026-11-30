import 'dart:convert';
import 'dart:typed_data';

import 'signature_store.dart';

/// İmzayı base64 `data:` adresine çevirir; adres doğrudan Firestore
/// belgesine (`tenantSignUrl` / `landlordSignUrl`) yazılır.
///
/// Ekip kararı (30.11.2026): imzalar Firebase Storage yerine Firestore'da
/// tutulur (Blaze planı gerekmez). İmza [maxSignatureBytes] (50 KB) ile
/// sınırlı olduğu için belge boyutu sınırına (1 MiB) yaklaşılmaz. Güvenlik
/// kuralları da adresin `data:image/png;base64,` ile başladığını ve
/// boyutunu kontrol eder.
class Base64SignatureStore implements SignatureStore {
  const Base64SignatureStore();

  @override
  Future<String> saveSignature({
    required String contractId,
    required SignatureSigner signer,
    required Uint8List pngBytes,
  }) async {
    checkSignaturePng(pngBytes);
    return 'data:image/png;base64,${base64Encode(pngBytes)}';
  }
}
