import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../auth/domain/app_user.dart';
import '../../../auth/providers/auth_providers.dart';
import '../../domain/contract.dart';
import '../../providers/contract_providers.dart';
import '../widgets/objection_dialog.dart';
import 'steps/dates_step.dart';
import 'steps/inventory_step.dart';
import 'steps/payment_step.dart';
import 'steps/property_step.dart';
import 'steps/special_terms_step.dart';
import 'steps/summary_step.dart';
import 'steps/tenant_step.dart';

/// Adım adım sözleşme oluşturma sihirbazı.
///
/// [initialContract] verilirse o taslak düzenlenir (`updateContract`),
/// verilmezse yeni sözleşme oluşturulur (`createContract`). Kaydedilince
/// sayfa, kaydedilen durumu ([ContractStatus]) sonuç olarak döndürür.
class ContractWizardScreen extends ConsumerStatefulWidget {
  const ContractWizardScreen({super.key, this.initialContract});

  final Contract? initialContract;

  @override
  ConsumerState<ContractWizardScreen> createState() =>
      _ContractWizardScreenState();
}

class _ContractWizardScreenState extends ConsumerState<ContractWizardScreen> {
  final List<GlobalKey<FormState>> _formKeys = List.generate(
    contractWizardStepTitles.length,
    (_) => GlobalKey<FormState>(),
  );

  /// Kaydetme sürerken hangi durumla kaydedildiği (`null` = boşta).
  ContractStatus? _savingStatus;

  /// Kaydetme sonrası veya çıkış onaylandığında geri gitmeye izin verir.
  bool _allowPop = false;

  NotifierProvider<ContractWizardController, ContractWizardState>
  get _provider => contractWizardProvider(widget.initialContract);

  void _onNext() {
    final ContractWizardState state = ref.read(_provider);
    final bool isValid =
        _formKeys[state.currentStep].currentState?.validate() ?? true;
    if (!isValid) return;
    FocusScope.of(context).unfocus();
    ref.read(_provider.notifier).nextStep();
  }

  void _onBack() {
    FocusScope.of(context).unfocus();
    ref.read(_provider.notifier).previousStep();
  }

  Future<void> _handlePop() async {
    final ContractWizardState state = ref.read(_provider);
    if (_savingStatus != null) return;
    if (state.currentStep > 0) {
      _onBack();
      return;
    }
    final bool leave = await _confirm(
      title: 'Sihirbazdan çıkılsın mı?',
      message: 'Kaydedilmemiş değişiklikler silinecek.',
      confirmLabel: 'Çık',
      confirmKey: const Key('confirm_leave'),
    );
    if (leave && mounted) {
      setState(() => _allowPop = true);
      Navigator.of(context).pop();
    }
  }

  Future<void> _save(AppUser landlord, ContractStatus status) async {
    if (status == ContractStatus.pending) {
      final String email = Contract.normalizeEmail(
        ref.read(_provider).tenantEmail,
      );
      final bool confirmed = await _confirm(
        title: 'Sözleşme kiracıya gönderilsin mi?',
        message:
            'Sözleşme $email adresine gönderilecek ve bundan sonra '
            'düzenlenemeyecek.',
        confirmLabel: 'Gönder',
        confirmKey: const Key('confirm_send'),
      );
      if (!confirmed || !mounted) return;
    }

    setState(() => _savingStatus = status);
    try {
      await ref
          .read(_provider.notifier)
          .save(status: status, landlord: landlord);
      if (!mounted) return;
      setState(() => _allowPop = true);
      Navigator.of(context).pop(status);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(contractErrorMessage(error))));
    } finally {
      if (mounted) setState(() => _savingStatus = null);
    }
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
    required Key confirmKey,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            key: confirmKey,
            // Temadaki tam genişlik ayarı diyalogda kullanılamaz.
            style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final AppUser? user = ref.watch(authStateChangesProvider).value;
    final Contract? initial = widget.initialContract;

    // Erişim kontrolü: buton kiracıdan gizli olsa da ekran ayrıca korunur.
    if (user == null || !user.isLandlord) {
      return const _BlockedScreen(
        message: 'Sözleşme oluşturma yalnızca ev sahipleri içindir.',
      );
    }
    if (initial != null &&
        (initial.landlordId != user.id || !initial.isEditable)) {
      return const _BlockedScreen(message: 'Bu sözleşme artık düzenlenemez.');
    }

    final ContractWizardState state = ref.watch(_provider);
    final ContractWizardController controller = ref.read(_provider.notifier);
    final int step = state.currentStep;
    final int total = contractWizardStepTitles.length;

    final Widget stepWidget = switch (step) {
      0 => PropertyStep(
        formKey: _formKeys[0],
        state: state,
        controller: controller,
      ),
      1 => TenantStep(
        formKey: _formKeys[1],
        state: state,
        controller: controller,
        landlordEmail: user.email,
      ),
      2 => PaymentStep(
        formKey: _formKeys[2],
        state: state,
        controller: controller,
      ),
      3 => DatesStep(
        formKey: _formKeys[3],
        state: state,
        controller: controller,
      ),
      4 => InventoryStep(
        formKey: _formKeys[4],
        state: state,
        controller: controller,
      ),
      5 => SpecialTermsStep(
        formKey: _formKeys[5],
        state: state,
        controller: controller,
      ),
      _ => SummaryStep(
        formKey: _formKeys[6],
        state: state,
        controller: controller,
        savingStatus: _savingStatus,
        onSaveDraft: () => _save(user, ContractStatus.draft),
        onSendToTenant: () => _save(user, ContractStatus.pending),
      ),
    };

    return PopScope(
      canPop: _allowPop || (step == 0 && !state.hasChanges),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handlePop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(state.isEditing ? 'Taslağı Düzenle' : 'Yeni Sözleşme'),
        ),
        body: Column(
          children: [
            _StepHeader(step: step, total: total),
            // Kiracı itiraz ettiyse not her adımda görünür; ev sahibi
            // düzeltip yeniden gönderince temizlenir.
            if (initial?.tenantObjection case final String objection)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: ObjectionNote(
                  key: const Key('wizard_objection'),
                  title: 'Kiracının itirazı',
                  objection: objection,
                  objectedAt: initial?.objectedAt,
                ),
              ),
            Expanded(
              child: KeyedSubtree(key: ValueKey(step), child: stepWidget),
            ),
            _BottomBar(
              showBack: step > 0,
              showNext: !state.isLastStep,
              enabled: _savingStatus == null,
              onBack: _onBack,
              onNext: _onNext,
            ),
          ],
        ),
      ),
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Adım ${step + 1} / $total',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.secondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            contractWizardStepTitles[step],
            key: const Key('wizard_step_title'),
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: (step + 1) / total,
            borderRadius: BorderRadius.circular(4),
            minHeight: 6,
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.showBack,
    required this.showNext,
    required this.enabled,
    required this.onBack,
    required this.onNext,
  });

  final bool showBack;
  final bool showNext;
  final bool enabled;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    if (!showBack && !showNext) return const SizedBox.shrink();

    return Material(
      elevation: 3,
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              if (showBack)
                Expanded(
                  child: OutlinedButton(
                    key: const Key('wizard_back'),
                    onPressed: enabled ? onBack : null,
                    child: const Text('Geri'),
                  ),
                ),
              if (showBack && showNext) const SizedBox(width: 12),
              if (showNext)
                Expanded(
                  child: FilledButton(
                    key: const Key('wizard_next'),
                    onPressed: enabled ? onNext : null,
                    child: const Text('İleri'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BlockedScreen extends StatelessWidget {
  const _BlockedScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sözleşme')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 48),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
