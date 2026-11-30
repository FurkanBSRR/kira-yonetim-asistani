import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../../core/services/pdf_service.dart';

/// PDF önizleme ekranı. Alttaki çubukta yazdırma ve paylaşma butonları
/// vardır (`printing` paketinin [PdfPreview] bileşeni).
///
/// PDF bir kez üretilir; sayfa yeniden çizildiğinde tekrar üretilmez.
class PdfPreviewScreen extends StatefulWidget {
  const PdfPreviewScreen({
    super.key,
    required this.title,
    required this.fileName,
    required this.generate,
  });

  final String title;

  /// Paylaşılan / kaydedilen dosyanın adı (ör. `kira-sozlesmesi-…pdf`).
  final String fileName;

  /// PDF baytlarını üretir. Hata olursa ekranda Türkçe mesaj gösterilir.
  final Future<Uint8List> Function() generate;

  @override
  State<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends State<PdfPreviewScreen> {
  late final Future<Uint8List> _bytes = widget.generate();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: PdfPreview(
        key: const Key('pdf_preview'),
        build: (_) => _bytes,
        pdfFileName: widget.fileName,
        allowPrinting: true,
        allowSharing: true,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        loadingWidget: const Center(child: CircularProgressIndicator()),
        onError: (context, error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              error is PdfServiceException
                  ? error.message
                  : 'PDF oluşturulamadı. Lütfen tekrar deneyin.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
