import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signature/signature.dart';

import '../../../core/services/signature_png_exporter.dart';
import '../../../core/services/signature_store.dart';
import '../domain/contract.dart';
import '../providers/contract_providers.dart';

/// Parmakla imza ekranı. Başarılı olursa güncel [Contract] ile kapanır.
///
/// Ekran bilerek kaydırılamaz: kaydırma imza çizimini bozar ve ekranda
/// klavye açılmaz. İmza alanı kalan boşluğu esnek şekilde doldurur.
class SignatureScreen extends ConsumerStatefulWidget {
  const SignatureScreen({
    super.key,
    required this.contract,
    required this.signer,
  });

  final Contract contract;
  final SignatureSigner signer;

  @override
  ConsumerState<SignatureScreen> createState() => _SignatureScreenState();
}

class _SignatureScreenState extends ConsumerState<SignatureScreen> {
  final SignatureController _controller = SignatureController(
    penStrokeWidth: 3,
    penColor: SignaturePngExporter.inkColor,
    strokeCap: StrokeCap.round,
    strokeJoin: StrokeJoin.round,
  );
  bool _accepted = false;

  bool get _isTenant => widget.signer == SignatureSigner.tenant;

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

    try {
      final Contract signed = await ref
          .read(contractActionsProvider.notifier)
          .sign(
            contract: widget.contract,
            signer: widget.signer,
            pngBytes: png,
          );
      if (!mounted) return;
      Navigator.of(context).pop(signed);
    } catch (error) {
      showError(
        contractErrorMessage(
          error,
          fallback: 'İmza kaydedilemedi. Lütfen tekrar deneyin.',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isBusy = ref.watch(contractActionsProvider).isLoading;

    // Kayıt sürerken geri tuşuyla çıkılmasın.
    return PopScope(canPop: !isBusy, child: _buildScaffold(theme, isBusy));
  }

  Widget _buildScaffold(ThemeData theme, bool isBusy) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sözleşmeyi İmzala')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.contract.propertyAddress,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                _isTenant
                    ? 'Aşağıdaki alana parmağınızla imzanızı atın. '
                          'İmzaladıktan sonra sözleşmenin hiçbir maddesi '
                          'değiştirilemez.'
                    : 'Aşağıdaki alana parmağınızla imzanızı atın. '
                          'İmzanızla birlikte sözleşme aktif olur ve '
                          'kilitlenir.',
                style: theme.textTheme.bodySmall,
              ),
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
                      absorbing: isBusy,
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
                    onPressed: _controller.isEmpty || isBusy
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
                onChanged: isBusy
                    ? null
                    : (value) => setState(() => _accepted = value ?? false),
                contentPadding: EdgeInsets.zero,
                dense: true,
                visualDensity: VisualDensity.compact,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  _isTenant
                      ? 'Sözleşmenin tüm maddelerini okudum ve kabul '
                            'ediyorum.'
                      : 'Sözleşmeyi onaylıyorum; aktif olup kilitleneceğini '
                            'biliyorum.',
                ),
              ),
              const SizedBox(height: 8),
              ListenableBuilder(
                listenable: _controller,
                builder: (context, _) => FilledButton.icon(
                  key: const Key('signature_save'),
                  onPressed: _controller.isEmpty || !_accepted || isBusy
                      ? null
                      : _save,
                  icon: isBusy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.draw_outlined),
                  label: Text(isBusy ? 'Kaydediliyor…' : 'İmzayı Kaydet'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
