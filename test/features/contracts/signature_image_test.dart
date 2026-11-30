import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/features/contracts/presentation/widgets/signature_image.dart';

Future<void> pumpSignature(WidgetTester tester, String url) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SignatureImage(url: url)),
    ),
  );
}

void main() {
  testWidgets('data: adresi bellekten gösterilir', (tester) async {
    await pumpSignature(tester, MockData.sampleTenantSignatureDataUrl);

    final Image image = tester.widget<Image>(
      find.byKey(const Key('signature_image_memory')),
    );
    expect(image.image, isA<MemoryImage>());
    expect(find.byKey(const Key('signature_image_error')), findsNothing);
  });

  testWidgets('https: adresi ağdan yüklenir', (tester) async {
    const url = 'https://example.com/signatures/contract_001_tenant.png';
    await pumpSignature(tester, url);

    final Image image = tester.widget<Image>(
      find.byKey(const Key('signature_image_network')),
    );
    expect(image.image, isA<NetworkImage>());
    expect((image.image as NetworkImage).url, url);
  });

  testWidgets('desteklenmeyen veya bozuk adres hata metni gösterir', (
    tester,
  ) async {
    for (final url in [
      'http://example.com/imza.png',
      'ftp://example.com/imza.png',
      'data:image/png;base64,%%%bozuk%%%',
      '',
    ]) {
      await pumpSignature(tester, url);
      expect(find.text('İmza görüntülenemedi'), findsOneWidget, reason: url);
    }
  });
}
