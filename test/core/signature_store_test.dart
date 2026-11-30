import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:rental_contract_app/core/services/mock_signature_store.dart';
import 'package:rental_contract_app/core/services/signature_png_exporter.dart';
import 'package:rental_contract_app/core/services/signature_store.dart';

/// Geçerli PNG başlığı + [size] bayta tamamlanmış sahte içerik.
Uint8List fakePng(int size) {
  final Uint8List bytes = Uint8List(size);
  bytes.setAll(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  return bytes;
}

/// Gerçekçi bir imza: birkaç dalgalı çizgi ve bir nokta.
List<List<ui.Offset>> sampleStrokes() => [
  [for (int i = 0; i <= 120; i++) ui.Offset(i * 2.5, 60 + (i % 20) * 3.0)],
  [for (int i = 0; i <= 60; i++) ui.Offset(40 + i * 4.0, 130 - i * 0.5)],
  [const ui.Offset(320, 40)],
];

void main() {
  group('MockSignatureStore', () {
    final store = MockSignatureStore(delay: Duration.zero);

    test('PNG imzasını base64 data: adresi olarak döndürür', () async {
      final Uint8List png = fakePng(1200);
      final String url = await store.saveSignature(
        contractId: 'contract_003',
        signer: SignatureSigner.tenant,
        pngBytes: png,
      );
      expect(url, startsWith('data:image/png;base64,'));
      expect(Uri.parse(url).data!.contentAsBytes(), png);
    });

    test('50 KB sınırındaki imza kabul edilir, aşan reddedilir', () async {
      await store.saveSignature(
        contractId: 'c',
        signer: SignatureSigner.landlord,
        pngBytes: fakePng(maxSignatureBytes),
      );
      await expectLater(
        store.saveSignature(
          contractId: 'c',
          signer: SignatureSigner.landlord,
          pngBytes: fakePng(maxSignatureBytes + 1),
        ),
        throwsA(
          isA<SignatureStoreException>().having(
            (e) => e.message,
            'message',
            signatureTooLargeMessage,
          ),
        ),
      );
    });

    test('PNG olmayan dosya reddedilir', () async {
      await expectLater(
        store.saveSignature(
          contractId: 'c',
          signer: SignatureSigner.tenant,
          pngBytes: Uint8List.fromList(utf8.encode('not a png')),
        ),
        throwsA(isA<SignatureStoreException>()),
      );
    });
  });

  group('SignaturePngExporter', () {
    testWidgets('boş imza için null döner', (tester) async {
      bool? isNull;
      await tester.runAsync(() async {
        isNull = await SignaturePngExporter.export([]) == null;
      });
      expect(isNull, isTrue);
    });

    testWidgets('sabit boyutlu, şeffaf ve 50 KB altında PNG üretir', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final Uint8List png = (await SignaturePngExporter.export(
          sampleStrokes(),
        ))!;
        expect(png.length, lessThan(maxSignatureBytes));
        expect(() => checkSignaturePng(png), returnsNormally);

        final ui.Codec codec = await ui.instantiateImageCodec(png);
        final ui.Image image = (await codec.getNextFrame()).image;
        expect(image.width, SignaturePngExporter.width);
        expect(image.height, SignaturePngExporter.height);

        final ByteData rgba = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        // Köşe pikseli tamamen şeffaf (alfa = 0).
        expect(rgba.getUint8(3), 0);
        // En az bir piksel mürekkeple boyanmış.
        bool hasInk = false;
        for (int i = 3; i < rgba.lengthInBytes; i += 4) {
          if (rgba.getUint8(i) > 0) {
            hasInk = true;
            break;
          }
        }
        expect(hasInk, isTrue);
        image.dispose();
      });
    });

    testWidgets('çizim boyutundan bağımsız olarak aynı boyutta PNG üretir', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final List<List<ui.Offset>> tiny = [
          [const ui.Offset(10, 10), const ui.Offset(12, 11)],
        ];
        final ui.Codec codec = await ui.instantiateImageCodec(
          (await SignaturePngExporter.export(tiny))!,
        );
        final ui.Image image = (await codec.getNextFrame()).image;
        expect(image.width, SignaturePngExporter.width);
        expect(image.height, SignaturePngExporter.height);
        image.dispose();
      });
    });
  });
}
