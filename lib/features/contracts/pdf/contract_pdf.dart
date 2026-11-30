import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/constants/contract_terms.dart';
import '../../../core/services/pdf_service.dart';
import '../../../core/utils/formatters.dart';
import '../domain/contract.dart';

/// Kira sözleşmesi PDF şablonu: taraflar, kiralanan, süre ve bedel,
/// demirbaşlar, özel şartlar (madde madde), genel şartlar ve imzalar.
///
/// Sözleşme henüz iki tarafça imzalanmadıysa (taslak / imza bekliyor) en
/// üstte "önizleme" uyarısı basılır. PDF resmi bir belge olduğu için TC
/// kimlik numaraları maskelenmeden yazılır; belgeyi yalnızca sözleşmenin
/// tarafları üretebilir.
abstract final class ContractPdf {
  static String fileName(Contract contract) =>
      'kira-sozlesmesi-${contract.id}.pdf';

  static Future<Uint8List> build(PdfService service, Contract contract) async {
    final int months = Formatters.monthsBetween(
      contract.startDate,
      contract.endDate,
    );
    final bool isSigned =
        contract.status == ContractStatus.active ||
        contract.status == ContractStatus.expired;

    final pw.Document doc = await service.newDocument(
      title: 'Kira Sözleşmesi',
      footerNote: ContractTerms.digitalNotice,
      build: (context) => [
        PdfService.header(
          'KİRA SÖZLEŞMESİ',
          'Sözleşme No: ${contract.id}  •  Düzenlenme: '
              '${Formatters.date(contract.createdAt)}  •  Durum: '
              '${contract.status.label}',
        ),
        if (!isSigned)
          PdfService.notice(
            'Önizleme: Bu sözleşme henüz iki tarafça imzalanmadı '
            '(durum: ${contract.status.label}). İmzalar tamamlanınca '
            'geçerli hale gelir.',
            color: const PdfColor.fromInt(0xFFB7791F),
          ),
        PdfService.sectionTitle('1. Taraflar'),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: _party('Kiraya Veren (Ev Sahibi)', [
                ('Ad Soyad', Formatters.orMissing(contract.landlordName)),
                ('TC Kimlik No', Formatters.orMissing(contract.landlordTcNo)),
                ('Telefon', Formatters.orMissing(contract.landlordPhone)),
              ]),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              child: _party('Kiracı', [
                ('Ad Soyad', Formatters.orMissing(contract.tenantName)),
                ('TC Kimlik No', Formatters.orMissing(contract.tenantTcNo)),
                ('Telefon', Formatters.orMissing(contract.tenantPhone)),
                ('E-posta', contract.tenantEmail),
              ]),
            ),
          ],
        ),
        PdfService.sectionTitle('2. Kiralanan'),
        PdfService.fieldTable([
          ('Adres', contract.propertyAddress),
          ('Mülk türü', contract.propertyType.label),
          ('DASK poliçe no', contract.daskPolicyNo ?? 'Belirtilmedi'),
        ]),
        PdfService.sectionTitle('3. Süre ve Kira Bedeli'),
        PdfService.fieldTable([
          ('Başlangıç tarihi', Formatters.date(contract.startDate)),
          ('Bitiş tarihi', Formatters.date(contract.endDate)),
          ('Süre', '$months ay'),
          ('Aylık kira', Formatters.currency(contract.monthlyRent)),
          ('Yıllık kira', Formatters.currency(contract.yearlyRent)),
          ('Depozito', Formatters.currency(contract.depositAmount)),
          ('Ödeme yöntemi', contract.paymentMethod.label),
          ('Ödeme günü', 'Her ayın ${contract.paymentDay}. günü'),
          ('Ev sahibi IBAN', Formatters.iban(contract.landlordIban)),
        ]),
        PdfService.sectionTitle('4. Demirbaşlar'),
        PdfService.itemList(
          contract.inventoryList,
          emptyText: 'Demirbaş belirtilmedi.',
        ),
        PdfService.sectionTitle('5. Özel Şartlar'),
        PdfService.itemList(
          contract.specialTerms,
          numbered: true,
          emptyText: 'Özel şart belirtilmedi.',
        ),
        PdfService.sectionTitle('6. Genel Şartlar'),
        PdfService.itemList(ContractTerms.general, numbered: true),
        PdfService.sectionTitle('7. İmzalar'),
        pw.Text(
          'Taraflar bu sözleşmenin tüm maddelerini okuyup kabul ettiklerini '
          'aşağıdaki imzalarıyla onaylar. İmza sırası: önce kiracı, sonra ev '
          'sahibi.',
          style: const pw.TextStyle(fontSize: 9),
        ),
        pw.SizedBox(height: 8),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: PdfService.signatureBox(
                role: 'Kiracı',
                name: Formatters.orMissing(contract.tenantName),
                signUrl: contract.tenantSignUrl,
                signedAtText: _dateTimeOrNull(contract.tenantSignedAt),
              ),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              child: PdfService.signatureBox(
                role: 'Kiraya Veren (Ev Sahibi)',
                name: Formatters.orMissing(contract.landlordName),
                signUrl: contract.landlordSignUrl,
                signedAtText: _dateTimeOrNull(contract.landlordSignedAt),
              ),
            ),
          ],
        ),
      ],
    );
    return doc.save();
  }

  static pw.Widget _party(String title, List<(String, String)> rows) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
            color: PdfService.teal,
          ),
        ),
        pw.SizedBox(height: 4),
        PdfService.fieldTable(rows),
      ],
    );
  }

  static String? _dateTimeOrNull(DateTime? value) =>
      value == null ? null : Formatters.dateTime(value);
}
