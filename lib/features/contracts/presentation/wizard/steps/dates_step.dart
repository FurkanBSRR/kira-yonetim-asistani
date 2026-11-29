import 'package:material_ui/material_ui.dart';

import '../../../../../core/utils/formatters.dart';
import '../../../../../core/utils/validators.dart';
import '../../../providers/contract_providers.dart';
import 'wizard_step_layout.dart';

/// Adım 4: Sözleşme başlangıç ve bitiş tarihleri.
class DatesStep extends StatefulWidget {
  const DatesStep({
    super.key,
    required this.formKey,
    required this.state,
    required this.controller,
  });

  final GlobalKey<FormState> formKey;
  final ContractWizardState state;
  final ContractWizardController controller;

  @override
  State<DatesStep> createState() => _DatesStepState();
}

class _DatesStepState extends State<DatesStep> {
  final GlobalKey<FormFieldState<DateTime>> _startKey =
      GlobalKey<FormFieldState<DateTime>>();
  final GlobalKey<FormFieldState<DateTime>> _endKey =
      GlobalKey<FormFieldState<DateTime>>();

  static final DateTime _firstDate = DateTime(2000);
  static final DateTime _lastDate = DateTime(2100);

  Future<void> _pickStart() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _startKey.currentState?.value ?? DateTime.now(),
      firstDate: _firstDate,
      lastDate: _lastDate,
      helpText: 'Başlangıç tarihini seçin',
    );
    if (picked == null || !mounted) return;

    widget.controller.setStartDate(picked);
    _startKey.currentState?.didChange(DateUtils.dateOnly(picked));

    // Bitiş tarihi boşsa veya artık geçersizse controller 1 yıl sonrasını
    // önerir; alanı da aynı değerle güncelle.
    final DateTime start = DateUtils.dateOnly(picked);
    final DateTime? end = _endKey.currentState?.value;
    if (end == null || !end.isAfter(start)) {
      _endKey.currentState?.didChange(
        DateTime(start.year + 1, start.month, start.day),
      );
    }
    _endKey.currentState?.validate();
  }

  Future<void> _pickEnd() async {
    final DateTime? start = _startKey.currentState?.value;
    final DateTime first = start == null
        ? _firstDate
        : start.add(const Duration(days: 1));
    DateTime initial =
        _endKey.currentState?.value ??
        (start == null
            ? DateTime.now()
            : DateTime(start.year + 1, start.month, start.day));
    if (initial.isBefore(first)) initial = first;

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: _lastDate,
      helpText: 'Bitiş tarihini seçin',
    );
    if (picked == null || !mounted) return;

    widget.controller.setEndDate(picked);
    _endKey.currentState?.didChange(DateUtils.dateOnly(picked));
  }

  @override
  Widget build(BuildContext context) {
    final DateTime? start = widget.state.startDate;
    final DateTime? end = widget.state.endDate;
    final bool hasValidRange =
        start != null && end != null && end.isAfter(start);

    return WizardStepLayout(
      formKey: widget.formKey,
      description:
          'Kira döneminin başlangıç ve bitiş tarihlerini seçin. Bitiş tarihi '
          'varsayılan olarak 1 yıl sonrası önerilir.',
      children: [
        FormField<DateTime>(
          key: _startKey,
          initialValue: start,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: Validators.startDate,
          builder: (field) => _DateTile(
            tileKey: const Key('wizard_start_date'),
            label: 'Başlangıç Tarihi',
            icon: Icons.event_available_outlined,
            value: field.value,
            errorText: field.errorText,
            onTap: _pickStart,
          ),
        ),
        const SizedBox(height: 16),
        FormField<DateTime>(
          key: _endKey,
          initialValue: end,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (value) =>
              Validators.endDate(_startKey.currentState?.value, value),
          builder: (field) => _DateTile(
            tileKey: const Key('wizard_end_date'),
            label: 'Bitiş Tarihi',
            icon: Icons.event_busy_outlined,
            value: field.value,
            errorText: field.errorText,
            onTap: _pickEnd,
          ),
        ),
        if (hasValidRange) ...[
          const SizedBox(height: 16),
          WizardInfoNote(
            icon: Icons.schedule_outlined,
            text:
                'Sözleşme süresi: '
                '${Formatters.monthsBetween(start, end)} ay '
                '(${Formatters.date(start)} – ${Formatters.date(end)})',
          ),
        ],
      ],
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.tileKey,
    required this.label,
    required this.icon,
    required this.value,
    required this.errorText,
    required this.onTap,
  });

  final Key tileKey;
  final String label;
  final IconData icon;
  final DateTime? value;
  final String? errorText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: tileKey,
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: const Icon(Icons.calendar_month_outlined),
          errorText: errorText,
        ),
        isEmpty: value == null,
        child: Text(value == null ? '' : Formatters.date(value!)),
      ),
    );
  }
}
