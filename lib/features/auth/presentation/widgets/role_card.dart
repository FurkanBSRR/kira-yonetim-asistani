import 'package:material_ui/material_ui.dart';

import '../../domain/app_user.dart';

/// Rollerin ekranda gösterilen simge ve açıklamaları.
extension UserRolePresentation on UserRole {
  IconData get icon => switch (this) {
    UserRole.landlord => Icons.home_work_outlined,
    UserRole.tenant => Icons.vpn_key_outlined,
  };

  String get description => switch (this) {
    UserRole.landlord => 'Mülkümü kiraya veriyorum, sözleşme oluşturacağım.',
    UserRole.tenant => 'Bana gönderilen kira sözleşmelerini göreceğim.',
  };
}

/// Seçilebilir rol kartı. Seçiliyken turkuaz çerçeve ve onay işareti
/// gösterir. Birden fazla kart aynı anda seçili olabilir.
class RoleCard extends StatelessWidget {
  const RoleCard({
    super.key,
    required this.role,
    required this.isSelected,
    required this.onTap,
  });

  final UserRole role;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Material(
      color: isSelected
          ? scheme.secondary.withValues(alpha: 0.10)
          : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected ? scheme.secondary : scheme.outlineVariant,
          width: isSelected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(role.icon, size: 36, color: scheme.primary),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      role.label,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(role.description, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                isSelected ? Icons.check_circle : Icons.circle_outlined,
                color: isSelected ? scheme.secondary : scheme.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
