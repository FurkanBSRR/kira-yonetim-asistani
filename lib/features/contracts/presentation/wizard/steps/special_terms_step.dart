import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/mock_data.dart';
import '../../../providers/contract_providers.dart';
import 'wizard_step_layout.dart';

/// Adım 6: Hazır özel şartlar (tek tıkla) + serbest metin.
class SpecialTermsStep extends StatelessWidget {
  const SpecialTermsStep({
    super.key,
    required this.formKey,
    required this.state,
    required this.controller,
  });

  final GlobalKey<FormState> formKey;
  final ContractWizardState state;
  final ContractWizardController controller;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return WizardStepLayout(
      formKey: formKey,
      description:
          'Sözleşmeye eklemek istediğiniz özel şartları seçin. Listede '
          'olmayan şartları aşağıya yazabilirsiniz.',
      children: [
        Text('Hazır şartlar', style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (int index, String term)
                  in MockData.predefinedSpecialTerms.indexed)
                CheckboxListTile(
                  key: Key('wizard_term_$index'),
                  value: state.selectedTerms.contains(term),
                  title: Text(term),
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (_) => controller.toggleTerm(term),
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        TextFormField(
          key: const Key('wizard_custom_terms'),
          initialValue: state.customTermsText,
          minLines: 3,
          maxLines: 8,
          maxLength: 1500,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Ek özel şartlar (opsiyonel)',
            helperText: 'Her satır sözleşmeye ayrı bir madde olarak eklenir.',
            alignLabelWithHint: true,
          ),
          onChanged: (value) =>
              controller.edit((s) => s.copyWith(customTermsText: value)),
        ),
      ],
    );
  }
}
