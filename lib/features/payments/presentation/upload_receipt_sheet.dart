import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/receipt_encoder.dart';
import '../../../core/utils/formatters.dart';
import '../../contracts/domain/contract.dart';
import '../data/receipt_picker.dart';
import '../domain/payment.dart';
import '../providers/payment_providers.dart';
import 'widgets/payment_widgets.dart';

/// Kiracının dekont yükleme penceresi.
///
/// - Normal ödeme: kiracı kaç aylık ödediğini seçer; tutar her zaman kira
///   tutarının katıdır (kısmi ödeme yoktur). Seçenekler [startMonthId]'den
///   başlayan art arda ödenmemiş ay sayısı kadardır (en fazla 6).
/// - Tamamlama ([shortReceipt] verilirse): tutar sabittir, eksik ödemenin
///   kalanıdır.
///
/// Başarılı olursa `true` döner.
Future<bool?> showUploadReceiptSheet(
  BuildContext context, {
  required Contract contract,
  required List<PaymentPeriod> periods,
  required String startMonthId,
  Receipt? shortReceipt,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _UploadReceiptSheet(
      contract: contract,
      periods: periods,
      startMonthId: startMonthId,
      shortReceipt: shortReceipt,
    ),
  );
}

class _UploadReceiptSheet extends ConsumerStatefulWidget {
  const _UploadReceiptSheet({
    required this.contract,
    required this.periods,
    required this.startMonthId,
    this.shortReceipt,
  });

  final Contract contract;
  final List<PaymentPeriod> periods;
  final String startMonthId;
  final Receipt? shortReceipt;

  @override
  ConsumerState<_UploadReceiptSheet> createState() =>
      _UploadReceiptSheetState();
}

class _UploadReceiptSheetState extends ConsumerState<_UploadReceiptSheet> {
  int _monthCount = 1;
  bool _isBusy = false;

  bool get _isTopUp => widget.shortReceipt != null;

  List<String> _monthIdsFor(int count) {
    final int start = widget.periods.indexWhere(
      (p) => p.monthId == widget.startMonthId,
    );
    return [
      for (int i = start; i < start + count; i++) widget.periods[i].monthId,
    ];
  }

  Future<void> _pickAndUpload(ReceiptSource source) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    void showError(Object error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              paymentErrorMessage(
                error,
                fallback: 'Dekont yüklenemedi. Lütfen tekrar deneyin.',
              ),
            ),
          ),
        );
    }

    final Uint8List? bytes;
    try {
      bytes = await ref.read(receiptPickerProvider).pick(source);
    } catch (_) {
      showError(
        const ReceiptException(
          'Dosya seçilemedi. Uygulamaya kamera / dosya izni verdiğinizden '
          'emin olun.',
        ),
      );
      return;
    }
    if (bytes == null || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final PaymentActionsController actions = ref.read(
        paymentActionsProvider.notifier,
      );
      if (_isTopUp) {
        await actions.uploadTopUp(
          contract: widget.contract,
          shortReceiptId: widget.shortReceipt!.id,
          bytes: bytes,
        );
      } else {
        await actions.uploadReceipt(
          contract: widget.contract,
          startMonthId: widget.startMonthId,
          monthCount: _monthCount,
          bytes: bytes,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _isBusy = false);
      showError(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    // autoDispose işlem provider'ı yükleme sürerken kapanmasın diye dinlenir.
    ref.watch(paymentActionsProvider);
    final ThemeData theme = Theme.of(context);
    final int maxCount = _isTopUp
        ? 1
        : payableMonthCount(widget.periods, widget.startMonthId);
    final double rent = widget.contract.monthlyRent;

    return SingleChildScrollView(
      key: const Key('upload_sheet'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _isTopUp ? 'Kalan tutarı tamamla' : 'Dekont yükle',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (_isTopUp) ...[
            Text(
              '${monthRangeLabel(widget.shortReceipt!.monthIds)} için '
              'eksik kalan tutarı ödeyip dekontunu yükleyin.',
            ),
            const SizedBox(height: 12),
            ListTile(
              key: const Key('upload_topup_amount'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.payments_outlined),
              title: Text(
                Formatters.currency(widget.shortReceipt!.remainingAmount!),
                style: theme.textTheme.titleMedium,
              ),
              subtitle: Text(
                'Önceki dekont: '
                '${Formatters.currency(widget.shortReceipt!.amount)}, '
                'hesaba geçen: '
                '${Formatters.currency(widget.shortReceipt!.receivedAmount!)}',
              ),
            ),
          ] else ...[
            const Text('Ne kadar ödüyorsunuz?'),
            const SizedBox(height: 4),
            RadioGroup<int>(
              groupValue: _monthCount,
              onChanged: (value) {
                if (!_isBusy && value != null) {
                  setState(() => _monthCount = value);
                }
              },
              child: Column(
                children: [
                  for (int count = 1; count <= maxCount; count++)
                    RadioListTile<int>(
                      key: Key('upload_months_$count'),
                      value: count,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '$count aylık • ${Formatters.currency(rent * count)}',
                      ),
                      subtitle: Text(monthRangeLabel(_monthIdsFor(count))),
                    ),
                ],
              ),
            ),
            Text(
              'Tutar kira bedelinin katı olmalıdır. Yükleyeceğiniz dekonttaki '
              'tutarın seçtiğinizle aynı olduğundan emin olun.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 16),
          if (_isBusy)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ReceiptSource source in ReceiptSource.values)
                  OutlinedButton.icon(
                    key: Key('receipt_source_${source.name}'),
                    onPressed: () => _pickAndUpload(source),
                    icon: Icon(switch (source) {
                      ReceiptSource.camera => Icons.photo_camera_outlined,
                      ReceiptSource.gallery => Icons.photo_library_outlined,
                      ReceiptSource.pdf => Icons.picture_as_pdf_outlined,
                    }),
                    label: Text(source.label),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          Text(
            'Fotoğraf (JPEG/PNG) veya PDF, en fazla 700 KB.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
