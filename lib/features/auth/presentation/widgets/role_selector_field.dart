import 'package:material_ui/material_ui.dart';

import '../../domain/app_user.dart';

/// Kayıt formunda Ev Sahibi / Kiracı seçimi yapan zorunlu form alanı.
///
/// [FormField] olduğu için `Form.validate()` çağrıldığında diğer alanlarla
/// birlikte doğrulanır ve seçim yapılmamışsa altında hata mesajı gösterir.
class RoleSelectorField extends FormField<UserRole> {
  RoleSelectorField({
    super.key,
    super.initialValue,
    super.enabled,
    ValueChanged<UserRole>? onChanged,
  }) : super(
         validator: (value) => value == null
             ? 'Lütfen rolünüzü seçin: Ev Sahibi veya Kiracı.'
             : null,
         builder: (FormFieldState<UserRole> field) {
           final ThemeData theme = Theme.of(field.context);

           void select(UserRole role) {
             field.didChange(role);
             onChanged?.call(role);
           }

           return Column(
             crossAxisAlignment: CrossAxisAlignment.start,
             children: [
               Text('Hesap türü', style: theme.textTheme.titleSmall),
               const SizedBox(height: 8),
               IntrinsicHeight(
                 child: Row(
                   crossAxisAlignment: CrossAxisAlignment.stretch,
                   children: [
                     Expanded(
                       child: _RoleCard(
                         key: const Key('role_landlord'),
                         role: UserRole.landlord,
                         icon: Icons.home_work_outlined,
                         description: 'Mülkümü kiraya veriyorum',
                         isSelected: field.value == UserRole.landlord,
                         hasError: field.hasError,
                         onTap: field.widget.enabled
                             ? () => select(UserRole.landlord)
                             : null,
                       ),
                     ),
                     const SizedBox(width: 12),
                     Expanded(
                       child: _RoleCard(
                         key: const Key('role_tenant'),
                         role: UserRole.tenant,
                         icon: Icons.person_outline,
                         description: 'Bir mülkü kiralıyorum',
                         isSelected: field.value == UserRole.tenant,
                         hasError: field.hasError,
                         onTap: field.widget.enabled
                             ? () => select(UserRole.tenant)
                             : null,
                       ),
                     ),
                   ],
                 ),
               ),
               if (field.hasError)
                 Padding(
                   padding: const EdgeInsets.only(top: 8, left: 12),
                   child: Text(
                     field.errorText!,
                     style: theme.textTheme.bodySmall?.copyWith(
                       color: theme.colorScheme.error,
                     ),
                   ),
                 ),
             ],
           );
         },
       );
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    super.key,
    required this.role,
    required this.icon,
    required this.description,
    required this.isSelected,
    required this.hasError,
    required this.onTap,
  });

  final UserRole role;
  final IconData icon;
  final String description;
  final bool isSelected;
  final bool hasError;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    final Color borderColor = isSelected
        ? scheme.secondary
        : hasError
        ? scheme.error
        : scheme.outlineVariant;

    return Material(
      color: isSelected
          ? scheme.secondary.withValues(alpha: 0.10)
          : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor, width: isSelected ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isSelected ? Icons.check_circle : icon,
                size: 36,
                color: isSelected ? scheme.secondary : scheme.primary,
              ),
              const SizedBox(height: 8),
              Text(
                role.label,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
