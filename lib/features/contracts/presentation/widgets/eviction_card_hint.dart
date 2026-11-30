import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/eviction_repository.dart';
import '../../domain/contract.dart';
import '../../domain/eviction_commitment.dart';
import '../../providers/eviction_providers.dart';

/// Aktif sözleşme kartında tahliye taahhütnamesiyle ilgili kısa uyarı.
///
/// - Ev sahibi: 30 günlük süre dolduysa ve talep yoksa "gönderebilirsiniz";
///   kiracı itiraz ettiyse "itiraz etti".
/// - Kiracı: talep imza bekliyorsa "imzanızı bekliyor".
///
/// Gösterilecek bir şey yoksa yer kaplamaz.
class EvictionCardHint extends ConsumerWidget {
  const EvictionCardHint({
    super.key,
    required this.contract,
    required this.isLandlordView,
  });

  final Contract contract;
  final bool isLandlordView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final EvictionCommitment? commitment = ref
        .watch(evictionCommitmentProvider(contract.id))
        .value;
    final EvictionStatus? status = commitment?.status;

    final String? text;
    if (isLandlordView) {
      final bool noRequest =
          status == null || status == EvictionStatus.cancelled;
      text = noRequest && isEvictionWindowOpen(contract)
          ? 'Tahliye taahhütnamesi gönderebilirsiniz'
          : status == EvictionStatus.objected
          ? 'Kiracı tahliye taahhütnamesine itiraz etti'
          : null;
    } else {
      text = status == EvictionStatus.requested
          ? 'Tahliye taahhütnamesi imzanızı bekliyor'
          : null;
    }
    if (text == null) return const SizedBox.shrink();

    final ThemeData theme = Theme.of(context);
    final Color color = status == EvictionStatus.objected
        ? theme.colorScheme.error
        : theme.colorScheme.secondary;
    return Padding(
      key: const Key('card_eviction_hint'),
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.assignment_turned_in_outlined, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
