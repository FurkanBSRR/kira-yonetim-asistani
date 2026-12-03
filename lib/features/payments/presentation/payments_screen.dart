import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../auth/domain/app_user.dart';
import '../../contracts/domain/contract.dart';
import '../../contracts/providers/contract_providers.dart';
import '../domain/payment.dart';
import '../providers/payment_providers.dart';
import 'receipt_screen.dart';
import 'upload_receipt_sheet.dart';
import 'widgets/payment_widgets.dart';

/// Sözleşmenin aylık kira listesi (aktif ve süresi dolmuş sözleşmeler).
///
/// Ayların listesi sözleşmeden hesaplanır; her ay durumunu (Ödenmedi,
/// Gecikti, Onay Bekliyor, Eksik Ödeme, Ödendi) ve dekontlarını gösterir.
/// - Kiracı: ödenmemiş aya dekont yükler (1–6 aylık), eksik ödemeyi
///   tamamlar.
/// - Ev sahibi: bekleyen dekontu inceler (onay / eksik / ret), elden alınan
///   kirayı işaretler.
class PaymentsScreen extends ConsumerWidget {
  const PaymentsScreen({
    super.key,
    required this.contractId,
    required this.viewerRole,
  });

  final String contractId;
  final UserRole viewerRole;

  bool get _isLandlordView => viewerRole == UserRole.landlord;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Contract? contract = ref
        .watch(contractByIdProvider(contractId))
        .value;
    final AsyncValue<PaymentLedger> ledger = ref.watch(
      paymentLedgerProvider(contractId),
    );
    // autoDispose işlem provider'ı açık pencereler sürerken kapanmasın.
    ref.watch(paymentActionsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Kira Ödemeleri')),
      body: contract == null
          ? const Center(child: CircularProgressIndicator())
          : ledger.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    paymentErrorMessage(
                      error,
                      fallback: 'Ödemeler yüklenemedi. Lütfen tekrar deneyin.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              data: (value) => _PaymentsList(
                contract: contract,
                periods: buildPaymentPeriods(contract, ledger: value),
                isLandlordView: _isLandlordView,
              ),
            ),
    );
  }
}

class _PaymentsList extends ConsumerWidget {
  const _PaymentsList({
    required this.contract,
    required this.periods,
    required this.isLandlordView,
  });

  final Contract contract;
  final List<PaymentPeriod> periods;
  final bool isLandlordView;

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _upload(
    BuildContext context,
    PaymentPeriod period, {
    Receipt? shortReceipt,
  }) async {
    final bool? done = await showUploadReceiptSheet(
      context,
      contract: contract,
      periods: periods,
      startMonthId: period.monthId,
      shortReceipt: shortReceipt,
    );
    if (done == true && context.mounted) {
      _snack(context, 'Dekont gönderildi. Ev sahibinin onayı bekleniyor.');
    }
  }

  void _openReceipt(BuildContext context, Receipt receipt) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReceiptScreen(
          contract: contract,
          receiptId: receipt.id,
          canReview: isLandlordView,
        ),
      ),
    );
  }

  Future<void> _markCash(
    BuildContext context,
    WidgetRef ref,
    PaymentPeriod period,
  ) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Elden alındı'),
            content: Text(
              '${monthLabel(period.dueDate)} kirasını '
              '(${Formatters.currency(period.amount)}) elden aldığınızı '
              'onaylıyor musunuz? Ay "Ödendi" olarak işaretlenecek.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                key: const Key('pay_cash_confirm'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Onayla'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !context.mounted) return;
    try {
      await ref
          .read(paymentActionsProvider.notifier)
          .markPaidInCash(contract, period.monthId);
      if (context.mounted) {
        _snack(context, '${monthLabel(period.dueDate)} ödendi işaretlendi.');
      }
    } catch (error) {
      if (context.mounted) _snack(context, paymentErrorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateTime now = DateTime.now();
    final bool isBusy = ref.watch(paymentActionsProvider).isLoading;
    final int paidCount = periods
        .where((p) => p.status == PaymentStatus.paid)
        .length;
    final List<PaymentPeriod> overdue = periods
        .where((p) => p.isOverdue(now))
        .toList();
    final bool canAct =
        contract.status == ContractStatus.active ||
        contract.status == ContractStatus.expired;

    return ListView(
      key: const Key('payments_list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _Summary(
          paidCount: paidCount,
          total: periods.length,
          paidAmount: paidCount * contract.monthlyRent,
          overdueCount: overdue.length,
          isLandlordView: isLandlordView,
        ),
        const SizedBox(height: 8),
        for (final PaymentPeriod period in periods)
          _PeriodCard(
            key: Key('pay_${period.monthId}'),
            period: period,
            isOverdue: period.isOverdue(now),
            actions: !canAct || isBusy
                ? const []
                : isLandlordView
                ? [
                    if (period.status == PaymentStatus.pending &&
                        period.currentReceipt != null)
                      FilledButton.tonal(
                        key: Key('pay_review_${period.monthId}'),
                        onPressed: () =>
                            _openReceipt(context, period.currentReceipt!),
                        child: const Text('Dekontu İncele'),
                      ),
                    if (period.status == PaymentStatus.unpaid)
                      TextButton(
                        key: Key('pay_cash_${period.monthId}'),
                        onPressed: () => _markCash(context, ref, period),
                        child: const Text('Elden Alındı'),
                      ),
                  ]
                : [
                    if (period.status == PaymentStatus.unpaid)
                      FilledButton.tonal(
                        key: Key('pay_upload_${period.monthId}'),
                        onPressed: () => _upload(context, period),
                        child: const Text('Dekont Yükle'),
                      ),
                    if (period.status == PaymentStatus.short &&
                        period.currentReceipt != null)
                      FilledButton.tonal(
                        key: Key('pay_topup_${period.monthId}'),
                        onPressed: () => _upload(
                          context,
                          period,
                          shortReceipt: period.currentReceipt,
                        ),
                        child: Text(
                          "Kalan ${Formatters.currency(period.remainingAmount ?? 0)}'yi Tamamla",
                        ),
                      ),
                  ],
            onOpenReceipt: (receipt) => _openReceipt(context, receipt),
          ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.paidCount,
    required this.total,
    required this.paidAmount,
    required this.overdueCount,
    required this.isLandlordView,
  });

  final int paidCount;
  final int total;
  final double paidAmount;
  final int overdueCount;
  final bool isLandlordView;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      key: const Key('payments_summary'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '$paidCount / $total ay ödendi',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: total == 0 ? 0 : paidCount / total,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
            const SizedBox(height: 8),
            Text(
              'Ödenen toplam: ${Formatters.currency(paidAmount)}',
              style: theme.textTheme.bodySmall,
            ),
            if (overdueCount > 0) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: AppColors.adaptive(context, AppColors.error),
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isLandlordView
                          ? '$overdueCount ayın ödemesi gecikti.'
                          : '$overdueCount ayın ödemesi gecikti. Lütfen '
                                'ödemenizi yapıp dekontu yükleyin.',
                      key: const Key('payments_overdue'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.adaptive(context, AppColors.error),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  const _PeriodCard({
    super.key,
    required this.period,
    required this.isOverdue,
    required this.actions,
    required this.onOpenReceipt,
  });

  final PaymentPeriod period;
  final bool isOverdue;
  final List<Widget> actions;
  final void Function(Receipt receipt) onOpenReceipt;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextStyle? meta = theme.textTheme.bodySmall;
    final Receipt? current = period.currentReceipt;
    final Receipt? rejected = period.status == PaymentStatus.unpaid
        ? period.lastRejected
        : null;

    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    monthLabel(period.dueDate),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                PaymentStatusChip(
                  key: Key('pay_status_${period.monthId}'),
                  status: period.status,
                  isOverdue: isOverdue,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${Formatters.currency(period.amount)} • Son ödeme: '
              '${Formatters.date(period.dueDate)}',
              style: meta,
            ),
            if (period.status == PaymentStatus.short && current != null) ...[
              const SizedBox(height: 8),
              Text(
                'Hesaba geçen: '
                '${Formatters.currency(current.receivedAmount ?? 0)} • Kalan: '
                '${Formatters.currency(current.remainingAmount ?? 0)}',
                style: meta?.copyWith(
                  color: AppColors.adaptive(context, AppColors.error),
                ),
              ),
            ],
            if (rejected?.note != null) ...[
              const SizedBox(height: 8),
              Text(
                'Son dekont reddedildi: ${rejected!.note}',
                key: Key('pay_rejected_${period.monthId}'),
                style: meta?.copyWith(color: theme.colorScheme.error),
              ),
            ],
            if (period.status == PaymentStatus.paid && current == null) ...[
              const SizedBox(height: 8),
              Text('Elden ödendi (dekontsuz).', style: meta),
            ],
            if (period.receipts.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final Receipt receipt in period.receipts)
                InkWell(
                  key: Key('pay_receipt_${receipt.id}'),
                  onTap: () => onOpenReceipt(receipt),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Icon(
                          receipt.isTopUp
                              ? Icons.add_card_outlined
                              : Icons.receipt_long_outlined,
                          size: 18,
                          color: theme.colorScheme.secondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${receipt.isTopUp ? 'Tamamlama' : 'Dekont'} • '
                            '${Formatters.currency(receipt.amount)}'
                            '${receipt.monthIds.length > 1 ? ' (${receipt.monthIds.length} aylık)' : ''}',
                            style: meta,
                          ),
                        ),
                        ReceiptStatusChip(status: receipt.status),
                      ],
                    ),
                  ),
                ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
