import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/pdf_service.dart';

/// PDF üretici. Yazı tipi bir kez yüklenip uygulama boyunca kullanılır.
/// Testlerde yerel yazı tipiyle çalışan bir [PdfService] ile değiştirilir.
final pdfServiceProvider = Provider<PdfService>((ref) => PdfService());
