import 'dart:convert';
import 'dart:typed_data';

import 'signature_store.dart';

/// Bellekte çalışan sahte imza deposu: PNG'yi base64 `data:` adresine
/// çevirir. Böylece mock akışta da gerçek imza ekranda görünür.
class MockSignatureStore implements SignatureStore {
  MockSignatureStore({this.delay = const Duration(milliseconds: 400)});

  /// Yükleme gecikmesini taklit eder. Testlerde `Duration.zero` verilir.
  final Duration delay;

  @override
  Future<String> saveSignature({
    required String contractId,
    required SignatureSigner signer,
    required Uint8List pngBytes,
  }) async {
    await Future<void>.delayed(delay);
    checkSignaturePng(pngBytes);
    return 'data:image/png;base64,${base64Encode(pngBytes)}';
  }
}
