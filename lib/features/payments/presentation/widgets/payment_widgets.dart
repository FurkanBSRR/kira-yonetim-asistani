import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../data/payment_repository.dart';
import '../../domain/payment.dart';

/// "Aralık 2026" biçiminde ay adı.
String monthLabel(DateTime dueDate) =>
    DateFormat('MMMM y', 'tr_TR').format(dueDate);

/// Ay kimliğinden (`2026-12`) ay adı.
String monthLabelOf(String monthId) {
  final List<String> parts = monthId.split('-');
  return monthLabel(DateTime(int.parse(parts[0]), int.parse(parts[1])));
}

/// Dekontun kapsadığı aylar: "Aralık 2026" veya "Aralık 2026 – Şubat 2027".
String monthRangeLabel(List<String> monthIds) {
  if (monthIds.isEmpty) return '';
  if (monthIds.length == 1) return monthLabelOf(monthIds.first);
  return '${monthLabelOf(monthIds.first)} – ${monthLabelOf(monthIds.last)}';
}

/// Ay durumuna göre renk ve metin. Son ödeme günü geçmiş ödenmemiş ay
/// "Gecikti" olarak kırmızı gösterilir.
class PaymentStatusChip extends StatelessWidget {
  const PaymentStatusChip({
    super.key,
    required this.status,
    this.isOverdue = false,
  });

  final PaymentStatus status;
  final bool isOverdue;

  @override
  Widget build(BuildContext context) {
    final (String label, Color color) = switch (status) {
      PaymentStatus.paid => (status.label, AppColors.success),
      PaymentStatus.pending => (status.label, AppColors.warning),
      PaymentStatus.short => (status.label, AppColors.error),
      PaymentStatus.unpaid when isOverdue => ('Gecikti', AppColors.error),
      PaymentStatus.unpaid => (status.label, Colors.blueGrey),
    };
    return _Chip(label: label, color: color);
  }
}

/// Dekont durumuna göre renkli etiket.
class ReceiptStatusChip extends StatelessWidget {
  const ReceiptStatusChip({super.key, required this.status});

  final ReceiptStatus status;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (status) {
      ReceiptStatus.confirmed => AppColors.success,
      ReceiptStatus.pending => AppColors.warning,
      ReceiptStatus.short => AppColors.error,
      ReceiptStatus.rejected => Colors.blueGrey,
    };
    return _Chip(label: status.label, color: color);
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // Koyu temada okunabilir ton.
    final Color color = AppColors.adaptive(context, this.color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Ev sahibinin ret nedenini yazdığı pencere. Gönderilirse kırpılmış
/// notu, vazgeçilirse `null` döndürür.
Future<String?> showRejectReceiptDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (_) => const _RejectDialog(),
  );
}

class _RejectDialog extends StatefulWidget {
  const _RejectDialog();

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Dekontu reddet'),
      scrollable: true,
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Hesabınıza hiç para geçmediyse reddedin (yanlış hesap, '
              'okunamayan veya geçersiz dekont). Para eksik geldiyse '
              '"Eksik Ödeme"yi seçin. Nedeni kiracı görecek.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('reject_note'),
              controller: _controller,
              autofocus: true,
              minLines: 2,
              maxLines: 5,
              maxLength: maxRejectionLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Ret nedeni',
                hintText: 'Örn. Hesabıma ödeme gelmedi.',
                alignLabelWithHint: true,
              ),
              validator: validateRejectionNote,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          key: const Key('reject_submit'),
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            Navigator.of(context).pop(_controller.text.trim());
          },
          child: const Text('Reddet'),
        ),
      ],
    );
  }
}

/// Eksik ödeme penceresi: ev sahibi hesabına gelen tutarı ve isteğe bağlı
/// bir not yazar. Sonuç: (gelen tutar, not) veya vazgeçilirse `null`.
Future<(double, String?)?> showShortPaymentDialog(
  BuildContext context, {
  required double receiptAmount,
}) {
  return showDialog<(double, String?)>(
    context: context,
    builder: (_) => _ShortDialog(receiptAmount: receiptAmount),
  );
}

class _ShortDialog extends StatefulWidget {
  const _ShortDialog({required this.receiptAmount});

  final double receiptAmount;

  @override
  State<_ShortDialog> createState() => _ShortDialogState();
}

class _ShortDialogState extends State<_ShortDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  String? _validateAmount(String? text) {
    final double? value = Formatters.parseAmount(text);
    if (value == null || value <= 0 || value >= widget.receiptAmount) {
      return receivedAmountInvalidMessage(widget.receiptAmount);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Eksik ödeme'),
      scrollable: true,
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Dekont ${Formatters.currency(widget.receiptAmount)} için '
              'yüklendi. Hesabınıza gerçekte ne kadar geçtiyse yazın; kiracı '
              'kalan tutarı tamamlama dekontuyla ödeyecek.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('short_amount'),
              controller: _amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Hesaba geçen tutar',
                suffixText: '₺',
              ),
              validator: _validateAmount,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('short_note'),
              controller: _note,
              maxLength: maxRejectionLength,
              decoration: const InputDecoration(
                labelText: 'Not (isteğe bağlı)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          key: const Key('short_submit'),
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            final String note = _note.text.trim();
            Navigator.of(context).pop((
              Formatters.parseAmount(_amount.text)!,
              note.isEmpty ? null : note,
            ));
          },
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}
