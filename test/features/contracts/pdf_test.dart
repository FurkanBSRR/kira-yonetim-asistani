import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/core/services/pdf_service.dart';
import 'package:rental_contract_app/features/contracts/domain/contract.dart';
import 'package:rental_contract_app/features/contracts/domain/eviction_commitment.dart';
import 'package:rental_contract_app/features/contracts/pdf/contract_pdf.dart';
import 'package:rental_contract_app/features/contracts/pdf/eviction_pdf.dart';

/// Flutter SDK'nın içindeki Roboto (Google Fonts'taki Roboto'nun aynısı).
/// Testler internete çıkmaz.
pw.Font robotoFromSdk(String file) {
  final String root = Platform.environment['FLUTTER_ROOT']!;
  final File font = File('$root/bin/cache/artifacts/material_fonts/$file');
  return pw.Font.ttf(font.readAsBytesSync().buffer.asByteData());
}

Future<pw.ThemeData> sdkRobotoTheme() async => pw.ThemeData.withFont(
  base: robotoFromSdk('roboto-regular.ttf'),
  bold: robotoFromSdk('roboto-bold.ttf'),
  italic: robotoFromSdk('roboto-italic.ttf'),
  boldItalic: robotoFromSdk('roboto-bolditalic.ttf'),
);

Contract mockContract(String id) =>
    Contract.fromMap(id, MockData.contracts.firstWhere((c) => c['id'] == id));

/// Sıkıştırılmamış PDF'in metin olarak okunabilen kısmı (yazı tipi adları,
/// resim nesneleri vb.).
String rawText(Uint8List bytes) => latin1.decode(bytes);

/// PDF içindeki resim nesnesi (`/Subtype/Image`).
final RegExp imageObject = RegExp(r'/Subtype\s*/Image');

void main() {
  final bool hasSdkFonts =
      Platform.environment['FLUTTER_ROOT'] != null &&
      File(
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
        'material_fonts/roboto-regular.ttf',
      ).existsSync();

  late PdfService service;
  setUp(() {
    service = PdfService(themeLoader: sdkRobotoTheme, compress: false);
  });

  group('Kira sözleşmesi PDF', () {
    test('her durumdaki mock sözleşme için PDF üretilir', () async {
      for (final Map<String, dynamic> map in MockData.contracts) {
        final Contract contract = mockContract(map['id'] as String);
        final Uint8List bytes = await ContractPdf.build(service, contract);
        expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-', reason: contract.id);
        // Türkçe karakterler için Roboto gömülü; desteklemeyen Helvetica
        // hiç kullanılmaz.
        final String raw = rawText(bytes);
        expect(raw, contains('Roboto'), reason: contract.id);
        expect(raw, isNot(contains('Helvetica')), reason: contract.id);
      }
    }, skip: !hasSdkFonts);

    test('base64 imzalar PDF\'e resim olarak eklenir', () async {
      // contract_006: kiracı (Mehmet) base64 imzayla imzalamış.
      final Contract signed = mockContract('contract_006');
      expect(signed.tenantSignUrl, startsWith('data:image/png;base64,'));
      final String raw = rawText(await ContractPdf.build(service, signed));
      expect(raw, matches(imageObject));

      // Taslakta imza yok, resim de yok.
      final String draft = rawText(
        await ContractPdf.build(service, mockContract('contract_004')),
      );
      expect(draft, isNot(matches(imageObject)));
    }, skip: !hasSdkFonts);

    test('dosya adı sözleşme kimliğini içerir', () {
      expect(
        ContractPdf.fileName(mockContract('contract_001')),
        'kira-sozlesmesi-contract_001.pdf',
      );
    });
  });

  group('Tahliye taahhütnamesi PDF', () {
    test('mock taahhüt için PDF üretilir ve imza eklenir', () async {
      final EvictionCommitment commitment = EvictionCommitment.fromMap(
        MockData.evictionCommitments.first,
      );
      final Contract contract = mockContract(commitment.contractId);
      final Uint8List bytes = await EvictionPdf.build(
        service,
        contract,
        commitment,
      );
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
      final String raw = rawText(bytes);
      expect(raw, contains('Roboto'));
      expect(raw, matches(imageObject));
      expect(
        EvictionPdf.fileName(contract),
        'tahliye-taahhutnamesi-contract_002.pdf',
      );
    }, skip: !hasSdkFonts);
  });

  group('PdfService', () {
    test(
      'yazı tipi yüklenemezse Türkçe hata verir ve tekrar denenebilir',
      () async {
        int attempts = 0;
        final PdfService failing = PdfService(
          themeLoader: () async {
            attempts++;
            throw const SocketException('offline');
          },
        );
        await expectLater(
          failing.theme(),
          throwsA(
            isA<PdfServiceException>().having(
              (e) => e.message,
              'message',
              contains('İnternet bağlantınızı'),
            ),
          ),
        );
        await expectLater(failing.theme(), throwsA(isA<PdfServiceException>()));
        expect(attempts, 2);
      },
    );

    test('imza resmi yalnızca geçerli data: adresinden üretilir', () {
      expect(
        PdfService.signatureImage(MockData.sampleTenantSignatureDataUrl),
        isNotNull,
      );
      expect(PdfService.signatureImage(null), isNull);
      expect(PdfService.signatureImage('https://example.com/imza.png'), isNull);
      expect(
        PdfService.signatureImage('data:image/png;base64,***bozuk***'),
        isNull,
      );
    });
  });
}
