import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Ekrana çizilen imzayı sabit boyutlu, şeffaf arka planlı PNG'ye çevirir.
///
/// İmza alanının boyutu cihaza göre değiştiği için çizgiler önce sınırlayıcı
/// kutuya göre ölçeklenir ve [width]×[height] tuvalin ortasına yerleştirilir.
/// Böylece her imza aynı boyutta olur ve tipik bir imza birkaç KB tutar
/// (sınır: `maxSignatureBytes`, 50 KB).
class SignaturePngExporter {
  SignaturePngExporter._();

  static const int width = 600;
  static const int height = 240;
  static const double padding = 16;
  static const double strokeWidth = 4;

  /// Lacivert mürekkep: açık ve koyu temada beyaz kutu üzerinde okunur.
  static const ui.Color inkColor = ui.Color(0xFF0B2545);

  /// [strokes]: her biri parmağın ekrandan kaldırılmadan çizdiği nokta
  /// listesi. Boşsa `null` döner.
  static Future<Uint8List?> export(List<List<ui.Offset>> strokes) async {
    final List<List<ui.Offset>> nonEmpty = strokes
        .where((stroke) => stroke.isNotEmpty)
        .toList();
    if (nonEmpty.isEmpty) return null;

    double minX = double.infinity, minY = double.infinity;
    double maxX = -double.infinity, maxY = -double.infinity;
    for (final List<ui.Offset> stroke in nonEmpty) {
      for (final ui.Offset p in stroke) {
        minX = math.min(minX, p.dx);
        minY = math.min(minY, p.dy);
        maxX = math.max(maxX, p.dx);
        maxY = math.max(maxY, p.dy);
      }
    }

    // Tek nokta veya düz çizgide sıfıra bölmeyi önle.
    final double boundsWidth = math.max(maxX - minX, 1);
    final double boundsHeight = math.max(maxY - minY, 1);
    final double inset = padding + strokeWidth;
    final double scale = math.min(
      (width - 2 * inset) / boundsWidth,
      (height - 2 * inset) / boundsHeight,
    );
    final double dx = (width - boundsWidth * scale) / 2 - minX * scale;
    final double dy = (height - boundsHeight * scale) / 2 - minY * scale;
    ui.Offset map(ui.Offset p) =>
        ui.Offset(p.dx * scale + dx, p.dy * scale + dy);

    final ui.Paint line = ui.Paint()
      ..color = inkColor
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round
      ..isAntiAlias = true;
    final ui.Paint dot = ui.Paint()
      ..color = inkColor
      ..style = ui.PaintingStyle.fill
      ..isAntiAlias = true;

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final ui.Canvas canvas = ui.Canvas(recorder);
    // Arka plan çizilmez: PNG şeffaf kalır.
    for (final List<ui.Offset> stroke in nonEmpty) {
      if (stroke.length == 1) {
        canvas.drawCircle(map(stroke.first), strokeWidth / 2, dot);
        continue;
      }
      final ui.Path path = ui.Path();
      final ui.Offset first = map(stroke.first);
      path.moveTo(first.dx, first.dy);
      for (final ui.Offset p in stroke.skip(1)) {
        final ui.Offset m = map(p);
        path.lineTo(m.dx, m.dy);
      }
      canvas.drawPath(path, line);
    }

    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(width, height);
    try {
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      return data?.buffer.asUint8List();
    } finally {
      image.dispose();
      picture.dispose();
    }
  }
}
