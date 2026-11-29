import 'package:material_ui/material_ui.dart';

import '../../../../../core/utils/formatters.dart';
import '../../../domain/contract.dart';
import '../../../providers/contract_providers.dart';
import 'wizard_step_layout.dart';

/// Adım 7: Tüm bilgilerin özeti, "Düzenle" bağlantıları ve kaydetme
/// butonları.
class SummaryStep extends StatelessWidget {
  const SummaryStep({
    super.key,
    required this.formKey,
    required this.state,
    required this.controller,
    required this.savingStatus,
    required this.onSaveDraft,
    required this.onSendToTenant,
  });

  final GlobalKey<FormState> formKey;
  final ContractWizardState state;
  final ContractWizardController controller;

  /// Kaydetme sürerken hangi butonun yükleniyor göstereceği (`null` = boşta).
  final ContractStatus? savingStatus;
  final VoidCallback onSaveDraft;
  final VoidCallback onSendToTenant;

  String _money(double? value) =>
      value == null ? '—' : Formatters.currency(value);

  String _date(DateTime? value) => value == null ? '—' : Formatters.date(value);

  @override
  Widget build(BuildContext context) {
    final bool isSaving = savingStatus != null;
    final String dask = state.daskPolicyNo.trim();

    return WizardStepLayout(
      formKey: formKey,
      description:
          'Bilgileri kontrol edin. Taslak olarak kaydedebilir veya kiracıya '
          'gönderebilirsiniz. Kiracıya gönderilen sözleşme artık düzenlenemez.',
      children: [
        _SummarySection(
          title: 'Mülk Bilgileri',
          onEdit: isSaving ? null : () => controller.goToStep(0),
          rows: [
            ('Adres', state.propertyAddress.trim()),
            ('Mülk tipi', state.propertyType?.label ?? '—'),
            ('DASK poliçe no', dask.isEmpty ? 'Belirtilmedi' : dask),
          ],
        ),
        _SummarySection(
          title: 'Kiracı Bilgileri',
          onEdit: isSaving ? null : () => controller.goToStep(1),
          rows: [('E-posta', Contract.normalizeEmail(state.tenantEmail))],
        ),
        _SummarySection(
          title: 'Ödeme Bilgileri',
          onEdit: isSaving ? null : () => controller.goToStep(2),
          rows: [
            ('Aylık kira', _money(state.monthlyRent)),
            ('Yıllık kira', _money(state.yearlyRent)),
            ('Depozito', _money(state.depositAmount)),
            (
              'IBAN',
              state.landlordIban.isEmpty
                  ? '—'
                  : Formatters.iban(state.landlordIban),
            ),
            ('Ödeme yöntemi', state.paymentMethod.label),
            (
              'Ödeme günü',
              state.paymentDay == null
                  ? '—'
                  : 'Her ayın ${state.paymentDay}. günü',
            ),
          ],
        ),
        _SummarySection(
          title: 'Sözleşme Tarihleri',
          onEdit: isSaving ? null : () => controller.goToStep(3),
          rows: [
            ('Başlangıç', _date(state.startDate)),
            ('Bitiş', _date(state.endDate)),
          ],
        ),
        _SummarySection(
          title: 'Demirbaşlar',
          onEdit: isSaving ? null : () => controller.goToStep(4),
          bullets: state.inventoryList,
          emptyText: 'Demirbaş eklenmedi.',
        ),
        _SummarySection(
          title: 'Özel Şartlar',
          onEdit: isSaving ? null : () => controller.goToStep(5),
          bullets: state.specialTerms,
          emptyText: 'Özel şart eklenmedi.',
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('wizard_send'),
          onPressed: isSaving ? null : onSendToTenant,
          icon: savingStatus == ContractStatus.pending
              ? const _ButtonSpinner()
              : const Icon(Icons.send_outlined),
          label: const Text('Kiracıya Gönder'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('wizard_save_draft'),
          onPressed: isSaving ? null : onSaveDraft,
          icon: savingStatus == ContractStatus.draft
              ? const _ButtonSpinner()
              : const Icon(Icons.save_outlined),
          label: const Text('Taslak Olarak Kaydet'),
        ),
      ],
    );
  }
}

class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}

class _SummarySection extends StatelessWidget {
  const _SummarySection({
    required this.title,
    required this.onEdit,
    this.rows = const [],
    this.bullets,
    this.emptyText = '',
  });

  final String title;
  final VoidCallback? onEdit;
  final List<(String, String)> rows;
  final List<String>? bullets;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<String>? items = bullets;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Düzenle'),
                ),
              ],
            ),
            for (final (String label, String value) in rows)
              Padding(
                padding: const EdgeInsets.only(top: 6, right: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 120,
                      child: Text(label, style: theme.textTheme.bodySmall),
                    ),
                    Expanded(
                      child: Text(value, style: theme.textTheme.bodyMedium),
                    ),
                  ],
                ),
              ),
            if (items != null && items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(emptyText, style: theme.textTheme.bodySmall),
              ),
            if (items != null)
              for (final String item in items)
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('•  '),
                      Expanded(child: Text(item)),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
