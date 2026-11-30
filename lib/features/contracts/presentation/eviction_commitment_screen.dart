import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../domain/contract.dart';
import '../domain/eviction_commitment.dart';
import '../providers/contract_providers.dart';
import '../providers/eviction_providers.dart';
import 'signature_pad_screen.dart';
import 'widgets/objection_dialog.dart';

/// Kiracının tahliye taahhütnamesi talebini incelediği ekran.
///
/// Belgeyi (taraflar, taahhüt metni, tahliye tarihi) gösterir. Kiracı
/// "Okudum, İmzala" ile imza ekranına geçer ya da "İtiraz Et" ile notunu
/// ev sahibine gönderir. Ekran güncel [EvictionCommitment] ile kapanır.
class EvictionCommitmentScreen extends ConsumerWidget {
  const EvictionCommitmentScreen({
    super.key,
    required this.contract,
    required this.commitment,
  });

  final Contract contract;
  final EvictionCommitment commitment;

  Future<void> _sign(BuildContext context, WidgetRef ref) async {
    final EvictionCommitment? signed = await Navigator.of(context).push(
      MaterialPageRoute<EvictionCommitment>(
        builder: (_) => SignaturePadScreen<EvictionCommitment>(
          title: 'Taahhütnameyi İmzala',
          headline: contract.propertyAddress,
          description:
              'Aşağıdaki alana parmağınızla imzanızı atın. Taahhütname '
              'imzalandıktan sonra değiştirilemez ve silinemez.',
          acceptLabel:
              '${Formatters.date(commitment.evictionDate)} tarihinde '
              'taşınmazı boşaltacağımı taahhüt ediyorum.',
          errorFallback: 'Taahhütname kaydedilemedi. Lütfen tekrar deneyin.',
          onSave: (pngBytes) => ref
              .read(evictionActionsProvider.notifier)
              .sign(
                contract: contract,
                existing: commitment,
                pngBytes: pngBytes,
              ),
        ),
      ),
    );
    if (signed != null && context.mounted) Navigator.of(context).pop(signed);
  }

  Future<void> _object(BuildContext context, WidgetRef ref) async {
    final String? objection = await showObjectionDialog(
      context,
      title: 'Taahhütnameye itiraz et',
      description:
          'Neye itiraz ettiğinizi yazın (ör. tahliye tarihi). Notunuz ev '
          'sahibine iletilir; ev sahibi tarihi düzeltip talebi yeniden '
          'gönderebilir.',
    );
    if (objection == null || !context.mounted) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      final EvictionCommitment updated = await ref
          .read(evictionActionsProvider.notifier)
          .object(contract: contract, objection: objection);
      if (context.mounted) Navigator.of(context).pop(updated);
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              contractErrorMessage(
                error,
                fallback: 'İtiraz gönderilemedi. Lütfen tekrar deneyin.',
              ),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // autoDispose işlem provider'ı kayıt sürerken kapanmasın diye dinlenir.
    final bool isBusy = ref.watch(evictionActionsProvider).isLoading;
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Tahliye Taahhütnamesi')),
      body: SafeArea(
        child: ListView(
          key: const Key('eviction_form'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(
              'Ev sahibiniz bu sözleşme için tahliye taahhütnamesi talep etti. '
              'Belgeyi okuyun; kabul ediyorsanız imzalayın, uygun değilse '
              'itiraz edin.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'TAHLİYE TAAHHÜTNAMESİ',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _Row(
                      'Ev sahibi',
                      Formatters.orMissing(contract.landlordName),
                    ),
                    _Row('Kiracı', Formatters.orMissing(contract.tenantName)),
                    _Row('Adres', contract.propertyAddress),
                    _Row(
                      'Tahliye tarihi',
                      Formatters.date(commitment.evictionDate),
                    ),
                    _Row('Taahhüt tarihi', 'İmzaladığınız gün'),
                    const Divider(height: 24),
                    Text(
                      EvictionCommitment.statement(
                        propertyAddress: contract.propertyAddress,
                        evictionDate: commitment.evictionDate,
                        landlordName: contract.landlordName,
                      ),
                      key: const Key('eviction_statement'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('eviction_sign'),
              onPressed: isBusy ? null : () => _sign(context, ref),
              icon: const Icon(Icons.draw_outlined),
              label: const Text('Okudum, İmzala'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('eviction_object'),
              onPressed: isBusy ? null : () => _object(context, ref),
              icon: const Icon(Icons.feedback_outlined),
              label: const Text('İtiraz Et'),
            ),
          ],
        ),
      ),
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
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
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
