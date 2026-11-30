import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/signature_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../auth/domain/app_user.dart';
import '../domain/contract.dart';
import '../providers/contract_providers.dart';
import 'signature_screen.dart';
import 'widgets/contract_card.dart';
import 'widgets/signature_image.dart';

/// Sözleşme detay / inceleme ekranı (ev sahibi ve kiracı için).
///
/// Tüm maddeleri, demirbaşları, özel şartları ve imza durumunu gösterir.
/// Alttaki işlem butonu role ve sözleşme durumuna göre değişir:
/// - Kiracı, henüz imzalamadı → "Sözleşmeyi İmzala"
/// - Ev sahibi, kiracı imzaladı → "İmzala ve Onayla"
/// - Ev sahibi, kiracı imzalamadı → "Geri Çek" (taslağa döndürür)
/// - Aktif → kilitli bilgisi
class ContractDetailScreen extends ConsumerWidget {
  const ContractDetailScreen({
    super.key,
    required this.contractId,
    required this.viewerRole,
  });

  final String contractId;

  /// Ana ekranda açık olan görünüm (Ev Sahibi / Kiracı).
  final UserRole viewerRole;

  bool get _isLandlordView => viewerRole == UserRole.landlord;

  Future<void> _openSignature(
    BuildContext context,
    Contract contract,
    SignatureSigner signer,
  ) async {
    final Contract? signed = await Navigator.of(context).push(
      MaterialPageRoute<Contract>(
        builder: (_) => SignatureScreen(contract: contract, signer: signer),
      ),
    );
    if (signed == null || !context.mounted) return;

    final String message = signed.status == ContractStatus.active
        ? 'Sözleşme imzalandı. Artık aktif ve düzenlemeye kilitli.'
        : 'Sözleşmeyi imzaladınız. Ev sahibinin imzası bekleniyor.';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _withdraw(
    BuildContext context,
    WidgetRef ref,
    Contract contract,
  ) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Sözleşmeyi geri çek'),
            content: const Text(
              'Sözleşme taslağa dönecek ve kiracı artık göremeyecek. '
              'Düzenledikten sonra yeniden gönderebilirsiniz.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                key: const Key('detail_withdraw_confirm'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Geri Çek'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !context.mounted) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(contractActionsProvider.notifier)
          .withdrawToDraft(contract);
      if (!context.mounted) return;
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Sözleşme taslağa geri çekildi. Düzenlemek için dokunun.',
            ),
          ),
        );
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              contractErrorMessage(
                error,
                fallback: 'Sözleşme geri çekilemedi. Lütfen tekrar deneyin.',
              ),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Contract?> contract = ref.watch(
      contractByIdProvider(contractId),
    );
    final bool isBusy = ref.watch(contractActionsProvider).isLoading;

    return Scaffold(
      appBar: AppBar(title: const Text('Sözleşme Detayı')),
      body: contract.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _CenteredMessage(
          message: contractErrorMessage(
            error,
            fallback: 'Sözleşme yüklenemedi. Lütfen tekrar deneyin.',
          ),
        ),
        data: (value) => value == null
            ? const _CenteredMessage(message: 'Sözleşme bulunamadı.')
            : _ContractDetailBody(
                contract: value,
                isLandlordView: _isLandlordView,
              ),
      ),
      bottomNavigationBar: switch (contract.value) {
        final Contract value? => _ActionBar(
          contract: value,
          isLandlordView: _isLandlordView,
          isBusy: isBusy,
          onSign: (signer) => _openSignature(context, value, signer),
          onWithdraw: () => _withdraw(context, ref, value),
        ),
        null => null,
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Gövde
// -----------------------------------------------------------------------------

class _ContractDetailBody extends StatelessWidget {
  const _ContractDetailBody({
    required this.contract,
    required this.isLandlordView,
  });

  final Contract contract;
  final bool isLandlordView;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final int months = Formatters.monthsBetween(
      contract.startDate,
      contract.endDate,
    );

    return ListView(
      key: const Key('detail_list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            ContractStatusChip(status: contract.status),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                contract.propertyType.label,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(contract.propertyAddress, style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        _StatusBanner(contract: contract, isLandlordView: isLandlordView),
        _Section(
          title: 'Mülk Bilgileri',
          icon: Icons.home_outlined,
          children: [
            _Field('Adres', contract.propertyAddress),
            _Field('Mülk türü', contract.propertyType.label),
            _Field('DASK poliçe no', contract.daskPolicyNo ?? 'Belirtilmedi'),
          ],
        ),
        _Section(
          key: const Key('detail_landlord'),
          title: 'Ev Sahibi',
          icon: Icons.home_work_outlined,
          children: [
            _Field('Ad Soyad', Formatters.orMissing(contract.landlordName)),
            _Field('TC Kimlik No', Formatters.maskTcNo(contract.landlordTcNo)),
            _Field('Telefon', Formatters.orMissing(contract.landlordPhone)),
          ],
        ),
        _Section(
          key: const Key('detail_tenant'),
          title: 'Kiracı',
          icon: Icons.person_outline,
          children: [
            // Kiracının ad/TC/telefonu imza anında kopyalanır.
            if (contract.isTenantSigned) ...[
              _Field('Ad Soyad', Formatters.orMissing(contract.tenantName)),
              _Field('TC Kimlik No', Formatters.maskTcNo(contract.tenantTcNo)),
              _Field('Telefon', Formatters.orMissing(contract.tenantPhone)),
            ],
            _Field('E-posta', contract.tenantEmail),
            if (!contract.isTenantSigned)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: _EmptyNote(
                  'Ad, TC kimlik no ve telefon imza sonrası görünecek.',
                ),
              ),
          ],
        ),
        _Section(
          title: 'Ödeme Bilgileri',
          icon: Icons.payments_outlined,
          children: [
            _Field('Aylık kira', Formatters.currency(contract.monthlyRent)),
            _Field('Yıllık kira', Formatters.currency(contract.yearlyRent)),
            _Field('Depozito', Formatters.currency(contract.depositAmount)),
            _Field('Ödeme yöntemi', contract.paymentMethod.label),
            _Field('Ödeme günü', 'Her ayın ${contract.paymentDay}. günü'),
            _Field(
              'Ev sahibi IBAN',
              Formatters.iban(contract.landlordIban),
              selectable: true,
            ),
          ],
        ),
        _Section(
          title: 'Sözleşme Süresi',
          icon: Icons.date_range_outlined,
          children: [
            _Field('Başlangıç', Formatters.date(contract.startDate)),
            _Field('Bitiş', Formatters.date(contract.endDate)),
            _Field('Süre', '$months ay'),
          ],
        ),
        _Section(
          title: 'Demirbaşlar',
          icon: Icons.chair_outlined,
          children: [
            if (contract.inventoryList.isEmpty)
              const _EmptyNote('Demirbaş eklenmedi.')
            else
              for (final String item in contract.inventoryList)
                _ListItem(marker: '•', text: item),
          ],
        ),
        _Section(
          title: 'Özel Şartlar',
          icon: Icons.gavel_outlined,
          children: [
            if (contract.specialTerms.isEmpty)
              const _EmptyNote('Özel şart eklenmedi.')
            else
              for (int i = 0; i < contract.specialTerms.length; i++)
                _ListItem(marker: '${i + 1}.', text: contract.specialTerms[i]),
          ],
        ),
        _Section(
          key: const Key('detail_signatures'),
          title: 'İmzalar',
          icon: Icons.draw_outlined,
          children: [
            _SignatureTile(
              key: const Key('detail_signature_tenant'),
              title: '1. Kiracı',
              signUrl: contract.tenantSignUrl,
              signedAt: contract.tenantSignedAt,
            ),
            const SizedBox(height: 12),
            _SignatureTile(
              key: const Key('detail_signature_landlord'),
              title: '2. Ev Sahibi',
              signUrl: contract.landlordSignUrl,
              signedAt: contract.landlordSignedAt,
            ),
          ],
        ),
      ],
    );
  }
}

/// Sırası gelen kişiyi ve kilit durumunu anlatan bilgi kartı.
class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.contract, required this.isLandlordView});

  final Contract contract;
  final bool isLandlordView;

  (IconData, String) _content() {
    switch (contract.status) {
      case ContractStatus.draft:
        return (Icons.edit_note, 'Bu sözleşme taslak; kiracı henüz göremez.');
      case ContractStatus.pending when !contract.isTenantSigned:
        return isLandlordView
            ? (
                Icons.hourglass_top,
                'Kiracının sözleşmeyi incelemesi ve imzalaması bekleniyor. '
                    'Kiracı imzalayana kadar sözleşmeyi geri çekip '
                    'düzenleyebilirsiniz.',
              )
            : (
                Icons.rate_review_outlined,
                'Sözleşmeyi dikkatlice inceleyin. İmzaladıktan sonra hiçbir '
                    'madde değiştirilemez; ardından ev sahibinin imzası '
                    'beklenir.',
              );
      case ContractStatus.pending:
        return isLandlordView
            ? (
                Icons.how_to_reg_outlined,
                'Kiracı sözleşmeyi imzaladı. İmzanızı eklediğinizde '
                    'sözleşme aktif olur ve kilitlenir.',
              )
            : (
                Icons.hourglass_top,
                'Sözleşmeyi imzaladınız. Ev sahibinin imzası bekleniyor.',
              );
      case ContractStatus.active:
        return (
          Icons.lock_outline,
          'Her iki taraf da imzaladı. Sözleşme aktif ve düzenlemeye kilitli.',
        );
      case ContractStatus.expired:
        return (Icons.event_busy_outlined, 'Bu sözleşmenin süresi doldu.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String text) = _content();
    final Color color = AppColors.contractStatusColor(contract.status.value);

    return Container(
      key: const Key('detail_status_banner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.secondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Etiket solda, değer sağda; dar ekranda değer alt satıra kayar.
class _Field extends StatelessWidget {
  const _Field(this.label, this.value, {this.selectable = false});

  final String label;
  final String value;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextStyle? valueStyle = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w500,
    );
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
          const SizedBox(width: 8),
          Expanded(
            child: selectable
                ? SelectableText(value, style: valueStyle)
                : Text(value, style: valueStyle),
          ),
        ],
      ),
    );
  }
}

class _ListItem extends StatelessWidget {
  const _ListItem({required this.marker, required this.text});

  final String marker;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 24, child: Text(marker)),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

class _SignatureTile extends StatelessWidget {
  const _SignatureTile({
    super.key,
    required this.title,
    required this.signUrl,
    required this.signedAt,
  });

  final String title;
  final String? signUrl;
  final DateTime? signedAt;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String? url = signUrl;
    final DateTime? at = signedAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Dar ekranda durum metni alt satıra kayar; taşma olmaz.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                textAlign: TextAlign.end,
                url == null
                    ? 'İmza bekleniyor'
                    : at == null
                    ? 'İmzalandı'
                    : 'İmzalandı: ${Formatters.dateTime(at)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: url == null
                      ? theme.colorScheme.onSurfaceVariant
                      : AppColors.success,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (url != null)
          SignatureImage(url: url)
        else
          Container(
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Icon(Icons.gesture, color: theme.colorScheme.outlineVariant),
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Alt işlem çubuğu
// -----------------------------------------------------------------------------

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.contract,
    required this.isLandlordView,
    required this.isBusy,
    required this.onSign,
    required this.onWithdraw,
  });

  final Contract contract;
  final bool isLandlordView;
  final bool isBusy;
  final void Function(SignatureSigner signer) onSign;
  final VoidCallback onWithdraw;

  @override
  Widget build(BuildContext context) {
    final bool isPending = contract.status == ContractStatus.pending;
    final Widget? child;

    if (!isLandlordView && isPending && !contract.isTenantSigned) {
      child = FilledButton.icon(
        key: const Key('detail_sign'),
        onPressed: isBusy ? null : () => onSign(SignatureSigner.tenant),
        icon: const Icon(Icons.draw_outlined),
        label: const Text('Sözleşmeyi İmzala'),
      );
    } else if (isLandlordView &&
        isPending &&
        contract.isTenantSigned &&
        !contract.isLandlordSigned) {
      child = FilledButton.icon(
        key: const Key('detail_sign'),
        onPressed: isBusy ? null : () => onSign(SignatureSigner.landlord),
        icon: const Icon(Icons.verified_outlined),
        label: const Text('İmzala ve Onayla'),
      );
    } else if (isLandlordView && contract.canWithdraw) {
      child = OutlinedButton.icon(
        key: const Key('detail_withdraw'),
        onPressed: isBusy ? null : onWithdraw,
        icon: isBusy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.undo),
        label: const Text('Geri Çek'),
      );
    } else if (contract.status == ContractStatus.active) {
      child = const _LockedNote();
    } else {
      child = null;
    }

    if (child == null) return const SizedBox.shrink();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: child,
      ),
    );
  }
}

class _LockedNote extends StatelessWidget {
  const _LockedNote();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      key: const Key('detail_locked'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.lock_outline, size: 18, color: theme.colorScheme.outline),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Sözleşme imzalandı ve kilitlendi.',
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  const _CenteredMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}
