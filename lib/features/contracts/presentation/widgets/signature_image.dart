import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// İmza resmini gösterir. İki adres türünü de destekler:
/// - `data:image/png;base64,...` → bellekten (`Image.memory`)
/// - `https://...` → ağdan (`Image.network`), yüklenirken gösterge ile
///
/// İmzalar şeffaf PNG ve lacivert mürekkeplidir; koyu temada da okunsun
/// diye her zaman beyaz bir kutunun içinde gösterilir. Adres çözülemez veya
/// resim yüklenemezse "İmza görüntülenemedi" yazar.
class SignatureImage extends StatefulWidget {
  const SignatureImage({super.key, required this.url, this.height = 96});

  final String url;
  final double height;

  @override
  State<SignatureImage> createState() => _SignatureImageState();
}

class _SignatureImageState extends State<SignatureImage> {
  /// `data:` adresinin çözülmüş hali. Her build'de base64 çözülmesin diye
  /// yalnızca adres değişince yeniden hesaplanır.
  Uint8List? _dataBytes;
  bool _isNetwork = false;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(SignatureImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _resolve();
  }

  void _resolve() {
    _dataBytes = null;
    _isNetwork = false;
    final Uri? uri = Uri.tryParse(widget.url.trim());
    if (uri == null) return;
    if (uri.scheme == 'data') {
      try {
        _dataBytes = uri.data?.contentAsBytes();
      } on FormatException {
        _dataBytes = null;
      }
    } else if (uri.scheme == 'https') {
      _isNetwork = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget content;
    final Uint8List? bytes = _dataBytes;
    if (bytes != null && bytes.isNotEmpty) {
      content = Image.memory(
        bytes,
        key: const Key('signature_image_memory'),
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const _SignatureError(),
      );
    } else if (_isNetwork) {
      content = Image.network(
        widget.url,
        key: const Key('signature_image_network'),
        fit: BoxFit.contain,
        loadingBuilder: (context, child, progress) => progress == null
            ? child
            : const Center(
                child: SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
        errorBuilder: (_, _, _) => const _SignatureError(),
      );
    } else {
      content = const _SignatureError();
    }

    return Container(
      height: widget.height,
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: content,
    );
  }
}

class _SignatureError extends StatelessWidget {
  const _SignatureError();

  @override
  Widget build(BuildContext context) {
    // Kutu her zaman beyaz olduğu için sabit gri renk kullanılır.
    const Color color = Color(0xFF6B7280);
    return const Center(
      key: Key('signature_image_error'),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_outlined, size: 20, color: color),
          SizedBox(width: 6),
          Flexible(
            child: Text(
              'İmza görüntülenemedi',
              style: TextStyle(color: color, fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
