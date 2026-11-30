import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:signature/signature.dart';

import '../../../core/services/signature_png_exporter.dart';
import '../providers/contract_providers.dart';

/// Genel parmakla imza ekranı. Sözleşme imzası ve tahliye taahhütnamesi
/// aynı ekranı kullanır; neyin imzalandığı [onSave] ile belirlenir.
///
/// İmza PNG'ye çevrilip [onSave]'e verilir. Başarılı olursa ekran
/// [onSave]'in sonucuyla kapanır; hata olursa Türkçe SnackBar gösterilir.
///
/// Ekran bilerek kaydırılamaz: kaydırma imza çizimini bozar ve ekranda
/// klavye açılmaz. İmza alanı kalan boşluğu esnek şekilde doldurur.
class SignaturePadScreen<T> extends StatefulWidget {
  const SignaturePadScreen({
    super.key,
    required this.title,
    required this.headline,
    required this.description,
    required this.acceptLabel,
    required this.errorFallback,
    required this.onSave,
  });

  /// Uygulama çubuğu başlığı.
  final String title;

  /// İmza alanının üstündeki kısa başlık (ör. mülk adresi).
  final String headline;

  /// İmzanın sonucunu anlatan açıklama.
  final String description;

  /// İmzalamadan önce işaretlenmesi gereken onay metni.
  final String acceptLabel;

  /// Bilinmeyen bir hatada gösterilecek mesaj.
  final String errorFallback;

  /// PNG imzasını kaydeder. Hata fırlatırsa ekran açık kalır.
  final Future<T> Function(Uint8List pngBytes) onSave;

  @override
  State<SignaturePadScreen<T>> createState() => _SignaturePadScreenState<T>();
}

class _SignaturePadScreenState<T> extends State<SignaturePadScreen<T>> {
  final SignatureController _controller = SignatureController(
    penStrokeWidth: 3,
    penColor: SignaturePngExporter.inkColor,
    strokeCap: StrokeCap.round,
    strokeJoin: StrokeJoin.round,
  );
  bool _accepted = false;
  bool _isBusy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    void showError(String message) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }

    final Uint8List? png = await SignaturePngExporter.export([
      for (final stroke in _controller.pointsToStrokes(3))
        [for (final point in stroke) point.offset],
    ]);
    if (png == null) {
      showError('Lütfen önce imzanızı atın.');
      return;
    }

    setState(() => _isBusy = true);
    try {
      final T result = await widget.onSave(png);
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      showError(contractErrorMessage(error, fallback: widget.errorFallback));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Kayıt sürerken geri tuşuyla çıkılmasın.
    return PopScope(canPop: !_isBusy, child: _buildScaffold(context));
  }

  Widget _buildScaffold(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.headline,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(widget.description, style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: DecoratedBox(
                    // Mürekkep lacivert; koyu temada da beyaz zemin.
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.colorScheme.outline,
                        width: 1.2,
                      ),
                    ),
                    child: AbsorbPointer(
                      absorbing: _isBusy,
                      child: Signature(
                        key: const Key('signature_pad'),
                        controller: _controller,
                        backgroundColor: Colors.transparent,
                        placeholder: const Text(
                          'İmzanızı buraya atın',
                          style: TextStyle(
                            color: Color(0xFF9CA3AF),
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              ListenableBuilder(
                listenable: _controller,
                builder: (context, _) => Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    key: const Key('signature_clear'),
                    onPressed: _controller.isEmpty || _isBusy
                        ? null
                        : _controller.clear,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Temizle'),
                  ),
                ),
              ),
              CheckboxListTile(
                key: const Key('signature_accept'),
                value: _accepted,
                onChanged: _isBusy
                    ? null
                    : (value) => setState(() => _accepted = value ?? false),
                contentPadding: EdgeInsets.zero,
                dense: true,
                visualDensity: VisualDensity.compact,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(widget.acceptLabel),
              ),
              const SizedBox(height: 8),
              ListenableBuilder(
                listenable: _controller,
                builder: (context, _) => FilledButton.icon(
                  key: const Key('signature_save'),
                  onPressed: _controller.isEmpty || !_accepted || _isBusy
                      ? null
                      : _save,
                  icon: _isBusy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.draw_outlined),
                  label: Text(_isBusy ? 'Kaydediliyor…' : 'İmzayı Kaydet'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
