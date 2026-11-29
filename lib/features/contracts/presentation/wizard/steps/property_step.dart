import 'package:material_ui/material_ui.dart';

import '../../../../../core/utils/validators.dart';
import '../../../domain/contract.dart';
import '../../../providers/contract_providers.dart';
import 'wizard_step_layout.dart';

/// Adım 1: Mülk adresi, mülk tipi ve opsiyonel DASK poliçe numarası.
class PropertyStep extends StatefulWidget {
  const PropertyStep({
    super.key,
    required this.formKey,
    required this.state,
    required this.controller,
  });

  final GlobalKey<FormState> formKey;
  final ContractWizardState state;
  final ContractWizardController controller;

  @override
  State<PropertyStep> createState() => _PropertyStepState();
}

class _PropertyStepState extends State<PropertyStep> {
  late final TextEditingController _addressController = TextEditingController(
    text: widget.state.propertyAddress,
  );
  late final TextEditingController _daskController = TextEditingController(
    text: widget.state.daskPolicyNo,
  );

  @override
  void dispose() {
    _addressController.dispose();
    _daskController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WizardStepLayout(
      formKey: widget.formKey,
      description: 'Kiraya verilecek mülkün açık adresini ve tipini girin.',
      children: [
        TextFormField(
          key: const Key('wizard_address'),
          controller: _addressController,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Açık Adres',
            hintText: 'Mahalle, cadde/sokak, kapı no, daire, ilçe / il',
            prefixIcon: Icon(Icons.location_on_outlined),
            alignLabelWithHint: true,
          ),
          validator: Validators.address,
          onChanged: (value) =>
              widget.controller.edit((s) => s.copyWith(propertyAddress: value)),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<PropertyType>(
          key: const Key('wizard_property_type'),
          initialValue: widget.state.propertyType,
          decoration: const InputDecoration(
            labelText: 'Mülk Tipi',
            prefixIcon: Icon(Icons.apartment_outlined),
          ),
          items: [
            for (final PropertyType type in PropertyType.values)
              DropdownMenuItem(value: type, child: Text(type.label)),
          ],
          validator: (value) =>
              value == null ? 'Lütfen mülk tipini seçin.' : null,
          onChanged: (value) =>
              widget.controller.edit((s) => s.copyWith(propertyType: value)),
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: const Key('wizard_dask'),
          controller: _daskController,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'DASK Poliçe No (opsiyonel)',
            helperText: 'Zorunlu Deprem Sigortası poliçe numarası',
            prefixIcon: Icon(Icons.shield_outlined),
          ),
          onChanged: (value) =>
              widget.controller.edit((s) => s.copyWith(daskPolicyNo: value)),
        ),
      ],
    );
  }
}
