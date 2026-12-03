import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/contract.dart';

/// Ana ekrandaki sözleşme kartı. [onTap] `null` ise kart tıklanamaz.
class ContractCard extends StatelessWidget {
  const ContractCard({
    super.key,
    required this.contract,
    required this.showTenantEmail,
    this.onTap,
    this.actionHint,
    this.footer,
  });

  final Contract contract;

  /// Ev sahibi görünümünde kiracının e-postası da gösterilir.
  final bool showTenantEmail;
  final VoidCallback? onTap;

  /// Kartın altında gösterilen ipucu (ör. "Düzenlemek için dokunun").
  final String? actionHint;

  /// İpucunun üstünde gösterilen ek bilgi (ör. tahliye taahhütnamesi
  /// durumu). Yoksa gösterilmez.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextStyle? meta = theme.textTheme.bodySmall;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ContractStatusChip(status: contract.status),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      contract.propertyType.label,
                      style: meta,
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                contract.propertyAddress,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              _InfoRow(
                icon: Icons.payments_outlined,
                text: '${Formatters.currency(contract.monthlyRent)} / ay',
              ),
              _InfoRow(
                icon: Icons.date_range_outlined,
                text:
                    '${Formatters.date(contract.startDate)} – '
                    '${Formatters.date(contract.endDate)}',
              ),
              if (showTenantEmail)
                _InfoRow(
                  icon: Icons.person_outline,
                  text: 'Kiracı: ${contract.tenantEmail}',
                ),
              // Kiracı itiraz ettiyse (taslak) ev sahibi notu kartta görür.
              if (showTenantEmail && contract.tenantObjection != null) ...[
                const SizedBox(height: 8),
                Row(
                  key: const Key('card_objection'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.feedback_outlined,
                      size: 16,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Kiracı itiraz etti: ${contract.tenantObjection}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: meta?.copyWith(color: theme.colorScheme.error),
                      ),
                    ),
                  ],
                ),
              ],
              ?footer,
              if (onTap != null && actionHint != null) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(
                        actionHint!,
                        overflow: TextOverflow.ellipsis,
                        style: meta?.copyWith(
                          color: theme.colorScheme.secondary,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: theme.colorScheme.secondary,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Sözleşme durumunu renkli etiket olarak gösterir.
class ContractStatusChip extends StatelessWidget {
  const ContractStatusChip({super.key, required this.status});

  final ContractStatus status;

  @override
  Widget build(BuildContext context) {
    final Color color = AppColors.adaptive(
      context,
      AppColors.contractStatusColor(status.value),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Text(
        status.label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Theme.of(context).colorScheme.outline),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
