import 'dart:convert';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// PDF üretiminde ortak altyapı: Türkçe karakter destekli yazı tipi,
/// renkler, imza resimleri ve sık kullanılan parçalar.
///
/// `pdf` paketinin varsayılan yazı tipi (Helvetica) Türkçe karakterleri
/// (ş, ğ, ı, İ…) desteklemez. Bu yüzden Roboto, `printing` paketi üzerinden
/// Google Fonts'tan yüklenir (ilk seferde internet gerekir, sonra önbellekten
/// gelir). Testlerde [themeLoader] ile yerel bir yazı tipi verilir.
class PdfService {
  PdfService({
    Future<pw.ThemeData> Function()? themeLoader,
    this.compress = true,
  }) : _themeLoader = themeLoader ?? _loadRobotoTheme;

  final Future<pw.ThemeData> Function() _themeLoader;

  /// PDF içeriği sıkıştırılsın mı? Testlerde `false` verilerek gömülü yazı
  /// tipi adları okunabilir.
  final bool compress;
  Future<pw.ThemeData>? _theme;

  /// Lacivert ve turkuaz (uygulama temasıyla aynı).
  static const PdfColor navy = PdfColor.fromInt(0xFF0B2545);
  static const PdfColor teal = PdfColor.fromInt(0xFF00A6A6);
  static const PdfColor muted = PdfColor.fromInt(0xFF5F6B7A);
  static const PdfColor line = PdfColor.fromInt(0xFFD5DBE3);
  static const PdfColor imageInk = PdfColor.fromInt(0xFF0B2545);

  /// Yazı tipi teması; bir kez yüklenir, sonra aynı tema kullanılır.
  /// Yüklenemezse (ör. internet yok) [PdfServiceException] fırlatır.
  Future<pw.ThemeData> theme() async {
    try {
      return await (_theme ??= _themeLoader());
    } catch (_) {
      _theme = null; // Sonraki denemede yeniden yüklensin.
      throw const PdfServiceException(
        'PDF için yazı tipi yüklenemedi. İnternet bağlantınızı kontrol edip '
        'tekrar deneyin.',
      );
    }
  }

  static Future<pw.ThemeData> _loadRobotoTheme() async {
    return pw.ThemeData.withFont(
      base: await PdfGoogleFonts.robotoRegular(),
      bold: await PdfGoogleFonts.robotoBold(),
      italic: await PdfGoogleFonts.robotoItalic(),
      boldItalic: await PdfGoogleFonts.robotoBoldItalic(),
    );
  }

  /// Ortak sayfa düzeni: A4, kenar boşlukları ve sayfa numaralı alt bilgi.
  Future<pw.Document> newDocument({
    required String title,
    required String footerNote,
    required List<pw.Widget> Function(pw.Context context) build,
  }) async {
    final pw.ThemeData pdfTheme = await theme();
    final pw.Document doc = pw.Document(
      compress: compress,
      title: title,
      author: 'Kira Asistanı',
      creator: 'Kira Asistanı',
    );
    doc.addPage(
      pw.MultiPage(
        theme: pdfTheme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 40, 40, 36),
        footer: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 12),
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: line, width: 0.6)),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Text(
                  footerNote,
                  style: const pw.TextStyle(fontSize: 7, color: muted),
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Text(
                'Sayfa ${context.pageNumber} / ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 8, color: muted),
              ),
            ],
          ),
        ),
        build: build,
      ),
    );
    return doc;
  }

  // ---------------------------------------------------------------------------
  // Ortak parçalar
  // ---------------------------------------------------------------------------

  /// Belge başlığı ve altında küçük açıklama satırı.
  static pw.Widget header(String title, String subtitle) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 18,
            fontWeight: pw.FontWeight.bold,
            color: navy,
            letterSpacing: 1.2,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Text(subtitle, style: const pw.TextStyle(fontSize: 9, color: muted)),
        pw.SizedBox(height: 8),
        pw.Container(height: 2, width: 60, color: teal),
        pw.SizedBox(height: 16),
      ],
    );
  }

  /// Numaralı bölüm başlığı.
  static pw.Widget sectionTitle(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 12, bottom: 6),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 11,
          fontWeight: pw.FontWeight.bold,
          color: navy,
        ),
      ),
    );
  }

  /// İki sütunlu etiket / değer tablosu.
  static pw.Widget fieldTable(List<(String, String)> rows) {
    return pw.Table(
      columnWidths: const {
        0: pw.FixedColumnWidth(130),
        1: pw.FlexColumnWidth(),
      },
      border: const pw.TableBorder(
        horizontalInside: pw.BorderSide(color: line, width: 0.5),
        top: pw.BorderSide(color: line, width: 0.5),
        bottom: pw.BorderSide(color: line, width: 0.5),
      ),
      children: [
        for (final (String label, String value) in rows)
          pw.TableRow(
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 4),
                child: pw.Text(
                  label,
                  style: const pw.TextStyle(fontSize: 9, color: muted),
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 4),
                child: pw.Text(value, style: const pw.TextStyle(fontSize: 9)),
              ),
            ],
          ),
      ],
    );
  }

  /// Madde işaretli veya numaralı liste. Boşsa [emptyText] yazılır.
  static pw.Widget itemList(
    List<String> items, {
    bool numbered = false,
    String emptyText = 'Belirtilmedi.',
  }) {
    if (items.isEmpty) {
      return pw.Text(
        emptyText,
        style: const pw.TextStyle(fontSize: 9, color: muted),
      );
    }
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < items.length; i++)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(
                  width: 18,
                  child: pw.Text(
                    numbered ? '${i + 1}.' : '•',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    items[i],
                    style: const pw.TextStyle(fontSize: 9, lineSpacing: 1.5),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Bir tarafın imza kutusu: unvan, ad, imza resmi ve imza tarihi.
  static pw.Widget signatureBox({
    required String role,
    required String name,
    required String? signUrl,
    required String? signedAtText,
  }) {
    final pw.MemoryImage? image = signatureImage(signUrl);
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: line, width: 0.8),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            role,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: navy,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(name, style: const pw.TextStyle(fontSize: 9)),
          pw.SizedBox(height: 6),
          pw.Container(
            height: 60,
            alignment: pw.Alignment.center,
            child: image != null
                ? pw.Image(image, fit: pw.BoxFit.contain)
                : pw.Text(
                    signUrl == null
                        ? 'İmza bekleniyor'
                        : 'İmza bu belgede gösterilemiyor',
                    style: const pw.TextStyle(fontSize: 8, color: muted),
                  ),
          ),
          pw.Divider(color: line, thickness: 0.6),
          pw.Text(
            signedAtText == null ? 'Tarih: —' : 'Tarih: $signedAtText',
            style: const pw.TextStyle(fontSize: 8, color: muted),
          ),
        ],
      ),
    );
  }

  /// Uyarı / bilgi kutusu (ör. "İmzalar tamamlanmadı").
  static pw.Widget notice(String text, {PdfColor color = teal}) {
    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(bottom: 8),
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: PdfColor(color.red, color.green, color.blue, 0.08),
        border: pw.Border.all(color: color, width: 0.8),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(text, style: const pw.TextStyle(fontSize: 9)),
    );
  }

  /// `data:image/png;base64,...` adresini PDF resmine çevirir. Başka bir
  /// adres türünde veya bozuk veride `null` döner (PDF yine üretilir).
  static pw.MemoryImage? signatureImage(String? url) {
    if (url == null || !url.startsWith('data:image/')) return null;
    final int comma = url.indexOf(',');
    if (comma == -1) return null;
    try {
      final Uint8List bytes = base64Decode(url.substring(comma + 1));
      return pw.MemoryImage(bytes);
    } catch (_) {
      return null;
    }
  }
}

/// PDF üretim hatası. [message] kullanıcıya gösterilebilecek Türkçe metindir.
class PdfServiceException implements Exception {
  const PdfServiceException(this.message);

  final String message;

  @override
  String toString() => 'PdfServiceException: $message';
}
