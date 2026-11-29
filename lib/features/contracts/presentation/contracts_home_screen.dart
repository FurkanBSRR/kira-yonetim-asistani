import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/domain/app_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../domain/contract.dart';
import '../providers/contract_providers.dart';
import 'widgets/contract_card.dart';
import 'wizard/contract_wizard_screen.dart';

/// Ana ekran: kullanıcının sözleşmelerini durum etiketleriyle listeler.
/// "Yeni Sözleşme" butonu yalnızca ev sahibine görünür.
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AsyncValue<void>>(authControllerProvider, (previous, next) {
      if (next.isLoading || !next.hasError) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(authErrorMessage(next.error))));
    });

    final bool isSigningOut = ref.watch(authControllerProvider).isLoading;
    final AsyncValue<List<Contract>> contracts = ref.watch(
      userContractsProvider,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sözleşmelerim'),
        actions: [
          IconButton(
            key: const Key('home_sign_out'),
            tooltip: 'Çıkış Yap',
            icon: const Icon(Icons.logout),
            onPressed: isSigningOut
                ? null
                : () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      floatingActionButton: user.isLandlord
          ? FloatingActionButton.extended(
              key: const Key('home_new_contract'),
              onPressed: () => _openWizard(context),
              icon: const Icon(Icons.add),
              label: const Text('Yeni Sözleşme'),
            )
          : null,
      body: contracts.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => const _MessageView(
          icon: Icons.cloud_off_outlined,
          message: 'Sözleşmeler yüklenemedi. Lütfen tekrar deneyin.',
        ),
        data: (items) => ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 96),
          children: [
            _UserHeader(user: user),
            if (items.isEmpty)
              _MessageView(
                icon: Icons.description_outlined,
                message: user.isLandlord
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
                  showTenantEmail: user.isLandlord,
                  // Şimdilik yalnızca taslaklar (ev sahibi tarafından)
                  // açılabilir; diğer durumlar Faz 2'de detay ekranına gidecek.
                  onTap: user.isLandlord && contract.isEditable
                      ? () => _openWizard(context, draft: contract)
                      : null,
                ),
          ],
        ),
      ),
    );
  }
}

class _UserHeader extends StatelessWidget {
  const _UserHeader({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String firstName = user.fullName.trim().split(RegExp(r'\s+')).first;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Merhaba, $firstName',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Chip(
            avatar: Icon(
              user.isLandlord ? Icons.home_work_outlined : Icons.person_outline,
              size: 18,
            ),
            label: Text(user.role.label),
            visualDensity: VisualDensity.compact,
          ),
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
