import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

import '../../../core/constants/contract_terms.dart';
import '../../../core/services/pdf_service.dart';
import '../../../core/utils/formatters.dart';
import '../domain/contract.dart';
import '../domain/eviction_commitment.dart';

/// Tahliye taahhütnamesi PDF şablonu: taraflar, kiralanan, kira
/// sözleşmesinin bilgileri, taahhüt metni, tarihler ve kiracı imzası.
abstract final class EvictionPdf {
  static String fileName(Contract contract) =>
      'tahliye-taahhutnamesi-${contract.id}.pdf';

  static Future<Uint8List> build(
    PdfService service,
    Contract contract,
    EvictionCommitment commitment,
  ) async {
    final pw.Document doc = await service.newDocument(
      title: 'Tahliye Taahhütnamesi',
      footerNote: ContractTerms.digitalNotice,
      build: (context) => [
        PdfService.header(
          'TAHLİYE TAAHHÜTNAMESİ',
          'Kira Sözleşmesi No: ${contract.id}  •  Taahhüt tarihi: '
              '${Formatters.date(commitment.commitmentDate ?? commitment.requestedAt)}',
        ),
        PdfService.sectionTitle('Kiraya Veren (Ev Sahibi)'),
        PdfService.fieldTable([
          ('Ad Soyad', Formatters.orMissing(contract.landlordName)),
          ('TC Kimlik No', Formatters.orMissing(contract.landlordTcNo)),
        ]),
        PdfService.sectionTitle('Kiracı (Taahhüt Eden)'),
        PdfService.fieldTable([
          ('Ad Soyad', Formatters.orMissing(contract.tenantName)),
          ('TC Kimlik No', Formatters.orMissing(contract.tenantTcNo)),
          ('Telefon', Formatters.orMissing(contract.tenantPhone)),
        ]),
        PdfService.sectionTitle('Kiralanan ve Kira Sözleşmesi'),
        PdfService.fieldTable([
          ('Adres', contract.propertyAddress),
          ('Mülk türü', contract.propertyType.label),
          (
            'Sözleşme süresi',
            '${Formatters.date(contract.startDate)} – '
                '${Formatters.date(contract.endDate)}',
          ),
          ('Aylık kira', Formatters.currency(contract.monthlyRent)),
        ]),
        PdfService.sectionTitle('Taahhüt'),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfService.line, width: 0.8),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Text(
            EvictionCommitment.statement(
              propertyAddress: contract.propertyAddress,
              evictionDate: commitment.evictionDate,
              landlordName: contract.landlordName,
            ),
            style: const pw.TextStyle(fontSize: 10, lineSpacing: 2),
          ),
        ),
        pw.SizedBox(height: 10),
        PdfService.fieldTable([
          (
            'Taahhüt tarihi',
            Formatters.date(
              commitment.commitmentDate ?? commitment.requestedAt,
            ),
          ),
          ('Tahliye tarihi', Formatters.date(commitment.evictionDate)),
        ]),
        pw.SizedBox(height: 16),
        pw.Row(
          children: [
            pw.Expanded(
              child: PdfService.signatureBox(
                role: 'Talep Eden (Ev Sahibi)',
                name: Formatters.orMissing(contract.landlordName),
                signUrl: commitment.landlordSignUrl,
                signedAtText: commitment.landlordSignedAt == null
                    ? null
                    : Formatters.dateTime(commitment.landlordSignedAt!),
              ),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              child: PdfService.signatureBox(
                role: 'Taahhüt Eden (Kiracı)',
                name: Formatters.orMissing(contract.tenantName),
                signUrl: commitment.tenantSignUrl,
                signedAtText: commitment.commitmentDate == null
                    ? null
                    : Formatters.dateTime(commitment.commitmentDate!),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 12),
        pw.Text(
          'Bu taahhüt, kiralananın kiracıya tesliminden sonra verilmiştir '
          '(Türk Borçlar Kanunu m. 352).',
          style: const pw.TextStyle(fontSize: 8, color: PdfService.muted),
        ),
      ],
    );
    return doc.save();
  }
}
