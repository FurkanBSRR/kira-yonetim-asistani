import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/receipt_encoder.dart';
import '../../../core/utils/formatters.dart';
import '../../contracts/domain/contract.dart';
import '../../contracts/presentation/pdf_preview_screen.dart';
import '../domain/payment.dart';
import '../providers/payment_providers.dart';
import 'widgets/payment_widgets.dart';

/// Dekont ekranı: dekontun kendisi (fotoğraf veya PDF) ve bilgileri.
///
/// [canReview] ise (ev sahibi, dekont onay bekliyor) altta üç işlem vardır:
/// - Onayla: tutarın tamamı geldi; kapsanan aylar ödendi olur.
/// - Eksik Ödeme: para geldi ama eksik; gelen tutar yazılır, kiracı kalanı
///   tamamlar.
/// - Reddet: para gelmedi; neden yazılır, aylar ödenmemiş olur.
class ReceiptScreen extends ConsumerWidget {
  const ReceiptScreen({
    super.key,
    required this.contract,
    required this.receiptId,
    required this.canReview,
  });

  final Contract contract;
  final String receiptId;
  final bool canReview;

  Future<void> _act(
    BuildContext context,
    Future<void> Function() action,
    String success,
  ) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      if (!context.mounted) return;
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(success)));
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(paymentErrorMessage(error))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isBusy = ref.watch(paymentActionsProvider).isLoading;
    final Receipt? receipt = ref
        .watch(paymentLedgerProvider(contract.id))
        .value
        ?.receiptById(receiptId);
    final PaymentActionsController actions = ref.read(
      paymentActionsProvider.notifier,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Dekont')),
      body: receipt == null
          ? const Center(child: CircularProgressIndicator())
          : _ReceiptBody(receipt: receipt),
      bottomNavigationBar:
          receipt == null ||
              !canReview ||
              receipt.status != ReceiptStatus.pending
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: isBusy
                    ? const SizedBox(
                        height: 48,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.icon(
                            key: const Key('receipt_confirm'),
                            onPressed: () => _act(
                              context,
                              () => actions.confirm(contract, receipt.id),
                              'Ödeme onaylandı.',
                            ),
                            icon: const Icon(Icons.check_circle_outline),
                            label: Text(
                              'Onayla • ${Formatters.currency(receipt.amount)} '
                              'geldi',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  key: const Key('receipt_short'),
                                  onPressed: () async {
                                    final result = await showShortPaymentDialog(
                                      context,
                                      receiptAmount: receipt.amount,
                                    );
                                    if (result == null || !context.mounted) {
                                      return;
                                    }
                                    await _act(
                                      context,
                                      () => actions.markShort(
                                        contract,
                                        receipt.id,
                                        receivedAmount: result.$1,
                                        note: result.$2,
                                      ),
                                      'Eksik ödeme kaydedildi. Kiracı kalan '
                                      'tutarı tamamlayacak.',
                                    );
                                  },
                                  child: const Text('Eksik Ödeme'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  key: const Key('receipt_reject'),
                                  onPressed: () async {
                                    final String? note =
                                        await showRejectReceiptDialog(context);
                                    if (note == null || !context.mounted) {
                                      return;
                                    }
                                    await _act(
                                      context,
                                      () => actions.reject(
                                        contract,
                                        receipt.id,
                                        note,
                                      ),
                                      'Dekont reddedildi; neden kiracıya '
                                      'iletildi.',
                                    );
                                  },
                                  child: const Text('Reddet'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
            ),
    );
  }
}

class _ReceiptBody extends StatelessWidget {
  const _ReceiptBody({required this.receipt});

  final Receipt receipt;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DecodedReceipt? decoded = decodeReceipt(receipt.receiptUrl);
    final double? received = receipt.receivedAmount;

    return ListView(
      key: const Key('receipt_list'),
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                receipt.isTopUp ? 'Tamamlama dekontu' : 'Kira dekontu',
                style: theme.textTheme.titleMedium,
              ),
            ),
            ReceiptStatusChip(status: receipt.status),
          ],
        ),
        const SizedBox(height: 12),
        _Row('Tutar', Formatters.currency(receipt.amount)),
        _Row(
          'Kapsadığı ay',
          '${monthRangeLabel(receipt.monthIds)}'
              '${receipt.monthIds.length > 1 ? ' (${receipt.monthIds.length} ay)' : ''}',
        ),
        _Row('Yüklendi', Formatters.dateTime(receipt.uploadedAt)),
        if (receipt.reviewedAt != null)
          _Row('İncelendi', Formatters.dateTime(receipt.reviewedAt!)),
        if (received != null) ...[
          _Row('Hesaba geçen', Formatters.currency(received)),
          _Row('Kalan', Formatters.currency(receipt.remainingAmount ?? 0)),
        ],
        if (receipt.note != null) ...[
          const SizedBox(height: 8),
          Text(
            receipt.status == ReceiptStatus.rejected
                ? 'Ret nedeni: ${receipt.note}'
                : 'Ev sahibinin notu: ${receipt.note}',
            key: const Key('receipt_note'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: receipt.status == ReceiptStatus.rejected
                  ? theme.colorScheme.error
                  : null,
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (decoded == null)
          const Text('Dekont görüntülenemiyor.')
        else if (decoded.type.isImage)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: InteractiveViewer(
              child: Image.memory(
                decoded.bytes,
                key: const Key('receipt_image'),
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) =>
                    const Text('Dekont görüntülenemiyor.'),
              ),
            ),
          )
        else
          OutlinedButton.icon(
            key: const Key('receipt_open_pdf'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PdfPreviewScreen(
                  title: 'Dekont',
                  fileName: 'dekont-${receipt.id}.pdf',
                  generate: () async => decoded.bytes,
                ),
              ),
            ),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('PDF Dekontu Aç'),
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
