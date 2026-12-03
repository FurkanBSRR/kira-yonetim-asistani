import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/presentation/widgets/role_card.dart';
import '../../auth/providers/active_role_provider.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/contract_repository.dart';
import '../domain/contract.dart';
import '../domain/contract_reminders.dart';
import '../providers/contract_providers.dart';
import '../providers/reminder_providers.dart';
import '../../calculator/presentation/rent_calculator_screen.dart';
import 'contract_detail_screen.dart';
import 'widgets/eviction_card_hint.dart';
import 'widgets/contract_card.dart';
import 'wizard/contract_wizard_screen.dart';

/// Ana ekran: açık olan role (Ev Sahibi / Kiracı) göre sözleşmeleri durum
/// etiketleriyle listeler. İki rolü olan kullanıcı üstteki geçişle görünümü
/// değiştirir. "Yeni Sözleşme" butonu yalnızca ev sahibi görünümünde vardır.
class ContractsHomeScreen extends ConsumerWidget {
  const ContractsHomeScreen({super.key, required this.user});

  final AppUser user;

  Future<void> _openWizard(BuildContext context, {Contract? draft}) async {
    final ContractStatus? savedStatus = await Navigator.of(context).push(
      MaterialPageRoute<ContractStatus>(
        builder: (_) => ContractWizardScreen(initialContract: draft),
      ),
    );
    if (savedStatus == null || !context.mounted) return;

    final String message = savedStatus == ContractStatus.pending
        ? 'Sözleşme kiracıya gönderildi.'
        : 'Sözleşme taslak olarak kaydedildi.';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _openDetail(BuildContext context, Contract contract, UserRole role) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ContractDetailScreen(contractId: contract.id, viewerRole: role),
      ),
    );
  }

  /// Kartta gösterilecek ipucu: sırası gelen kişiye işlem önerir.
  static String _actionHint(Contract contract, {required bool isLandlord}) {
    if (contract.isEditable) return 'Düzenlemek için dokunun';
    if (contract.status == ContractStatus.pending) {
      if (!isLandlord && !contract.isTenantSigned) {
        return 'İncelemek ve imzalamak için dokunun';
      }
      if (isLandlord && contract.isTenantSigned) {
        return 'İmzanız bekleniyor, dokunun';
      }
    }
    return 'İncelemek için dokunun';
  }

  /// Kullanıcının henüz sahip olmadığı rolü ekler ve görünümü o role
  /// geçirir.
  Future<void> _addRole(
    BuildContext context,
    WidgetRef ref,
    UserRole role,
  ) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text('${role.label} olarak da kullan'),
            content: Text(
              '${role.description}\n\nBu rol hesabınıza eklenecek ve '
              'üstteki geçişle iki görünüm arasında geçebileceksiniz.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                key: const Key('home_add_role_confirm'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Ekle'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;

    await ref.read(authControllerProvider.notifier).addRoles({role});
    if (ref.read(authControllerProvider).hasError) return;
    ref.read(activeRoleProvider.notifier).select(role);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('${role.label} rolü hesabınıza eklendi.')),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Süresi dolan sözleşmeleri günceller ve yerel bildirimleri planlar.
    ref.watch(reminderSyncProvider);
    ref.listen<AsyncValue<void>>(authControllerProvider, (previous, next) {
      if (next.isLoading || !next.hasError) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(authErrorMessage(next.error))));
    });

    final bool isBusy = ref.watch(authControllerProvider).isLoading;
    final UserRole activeRole =
        ref.watch(activeRoleProvider) ?? user.sortedRoles.first;
    final bool isLandlordView = activeRole == UserRole.landlord;
    final List<UserRole> missingRoles = UserRole.values
        .where((role) => !user.roles.contains(role))
        .toList();
    final AsyncValue<List<Contract>> contracts = ref.watch(
      userContractsProvider,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sözleşmelerim'),
        actions: [
          if (missingRoles.isNotEmpty)
            PopupMenuButton<UserRole>(
              key: const Key('home_menu'),
              tooltip: 'Diğer seçenekler',
              enabled: !isBusy,
              onSelected: (role) => _addRole(context, ref, role),
              itemBuilder: (_) => [
                for (final UserRole role in missingRoles)
                  PopupMenuItem<UserRole>(
                    key: Key('home_add_role_${role.value}'),
                    value: role,
                    child: ListTile(
                      leading: Icon(role.icon),
                      title: Text('${role.label} olarak da kullan'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
              ],
            ),
          IconButton(
            key: const Key('home_calculator'),
            tooltip: 'Kira Zam Hesaplayıcısı',
            icon: const Icon(Icons.calculate_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const RentCalculatorScreen(),
              ),
            ),
          ),
          IconButton(
            key: const Key('home_sign_out'),
            tooltip: 'Çıkış Yap',
            icon: const Icon(Icons.logout),
            onPressed: isBusy
                ? null
                : () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      floatingActionButton: isLandlordView
          ? FloatingActionButton.extended(
              key: const Key('home_new_contract'),
              onPressed: () => _openWizard(context),
              icon: const Icon(Icons.add),
              label: const Text('Yeni Sözleşme'),
            )
          : null,
      body: contracts.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _MessageView(
          icon: Icons.cloud_off_outlined,
          message: error is ContractException
              ? error.message
              : 'Sözleşmeler yüklenemedi. Lütfen tekrar deneyin.',
        ),
        data: (items) => ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 96),
          children: [
            _UserHeader(user: user, activeRole: activeRole),
            // Bitişine 30 günden az kalan aktif sözleşmeler (Chrome'da
            // bildirim olmadığı için hatırlatma burada da görünür).
            for (final Contract contract in items)
              if (endingSoonMessage(contract, DateTime.now())
                  case final String message)
                _ReminderBanner(
                  key: Key('home_reminder_${contract.id}'),
                  title: contract.propertyAddress,
                  message: isLandlordView
                      ? message
                      : '$message Taşınacaksanız en geç '
                            '${Formatters.date(tenantNoticeDeadline(contract))} '
                            'tarihine kadar ev sahibinize bildirin.',
                  onTap: () => _openDetail(context, contract, activeRole),
                ),
            if (items.isEmpty)
              _MessageView(
                icon: Icons.description_outlined,
                message: isLandlordView
                    ? 'Henüz sözleşmeniz yok. "Yeni Sözleşme" ile ilk '
                          'sözleşmenizi oluşturun.'
                    : 'Size gönderilmiş bir sözleşme bulunmuyor. Ev '
                          'sahibiniz sözleşmeyi ${user.email} adresine '
                          'gönderdiğinde burada görünecek.',
              )
            else
              for (final Contract contract in items)
                ContractCard(
                  key: ValueKey(contract.id),
                  contract: contract,
                  showTenantEmail: isLandlordView,
                  // Taslaklar sihirbazda düzenlenir; diğer tüm durumlar
                  // detay / inceleme ekranında açılır.
                  onTap: isLandlordView && contract.isEditable
                      ? () => _openWizard(context, draft: contract)
                      : () => _openDetail(context, contract, activeRole),
                  actionHint: _actionHint(contract, isLandlord: isLandlordView),
                  footer: contract.status == ContractStatus.active
                      ? EvictionCardHint(
                          contract: contract,
                          isLandlordView: isLandlordView,
                        )
                      : null,
                ),
          ],
        ),
      ),
    );
  }
}

class _UserHeader extends ConsumerWidget {
  const _UserHeader({required this.user, required this.activeRole});

  final AppUser user;
  final UserRole activeRole;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final String firstName = user.fullName.trim().split(RegExp(r'\s+')).first;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Merhaba, $firstName',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (!user.hasBothRoles)
                Chip(
                  avatar: Icon(activeRole.icon, size: 18),
                  label: Text(activeRole.label),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          if (user.hasBothRoles) ...[
            const SizedBox(height: 12),
            SegmentedButton<UserRole>(
              key: const Key('home_role_switch'),
              segments: [
                for (final UserRole role in user.sortedRoles)
                  ButtonSegment<UserRole>(
                    value: role,
                    icon: Icon(role.icon),
                    label: Text(
                      role.label,
                      key: Key('home_role_${role.value}'),
                    ),
                  ),
              ],
              selected: {activeRole},
              showSelectedIcon: false,
              onSelectionChanged: (selection) =>
                  ref.read(activeRoleProvider.notifier).select(selection.first),
            ),
          ],
        ],
      ),
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: Column(
        children: [
          Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// Bitişi yaklaşan sözleşme için uygulama içi hatırlatma kartı.
class _ReminderBanner extends StatelessWidget {
  const _ReminderBanner({
    super.key,
    required this.title,
    required this.message,
    required this.onTap,
  });

  final String title;
  final String message;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      color: AppColors.warning.withValues(alpha: 0.12),
      child: ListTile(
        onTap: onTap,
        leading: const Icon(
          Icons.event_note_outlined,
          color: AppColors.warning,
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall,
        ),
        subtitle: Text(message),
      ),
    );
  }
}
