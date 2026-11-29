import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/mock_data.dart';
import '../../../providers/contract_providers.dart';
import 'wizard_step_layout.dart';

/// Adım 5: Mülkle birlikte teslim edilen demirbaşlar (opsiyonel).
class InventoryStep extends StatefulWidget {
  const InventoryStep({
    super.key,
    required this.formKey,
    required this.state,
    required this.controller,
  });

  final GlobalKey<FormState> formKey;
  final ContractWizardState state;
  final ContractWizardController controller;

  @override
  State<InventoryStep> createState() => _InventoryStepState();
}

class _InventoryStepState extends State<InventoryStep> {
  final TextEditingController _itemController = TextEditingController();
  String? _itemError;

  @override
  void dispose() {
    _itemController.dispose();
    super.dispose();
  }

  void _addItem() {
    final String text = _itemController.text.trim();
    if (text.isEmpty) {
      setState(() => _itemError = 'Lütfen bir demirbaş adı yazın.');
      return;
    }
    final bool added = widget.controller.addInventoryItem(text);
    setState(() {
      _itemError = added ? null : 'Bu demirbaş zaten listede.';
      if (added) _itemController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<String> selected = widget.state.inventoryList;

    return WizardStepLayout(
      formKey: widget.formKey,
      description:
          'Mülkle birlikte teslim edilen eşyaları seçin veya ekleyin. Bu adım '
          'opsiyoneldir; demirbaş yoksa "İleri" ile geçebilirsiniz.',
      children: [
        Text('Sık kullanılanlar', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final String item in MockData.commonInventoryItems)
              FilterChip(
                label: Text(item),
                selected: selected.contains(item),
                onSelected: (_) => widget.controller.toggleInventoryItem(item),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                key: const Key('wizard_inventory_input'),
                controller: _itemController,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addItem(),
                decoration: InputDecoration(
                  labelText: 'Listede olmayan demirbaş',
                  hintText: 'ör. Şofben',
                  errorText: _itemError,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: IconButton.filled(
                key: const Key('wizard_inventory_add'),
                tooltip: 'Demirbaş ekle',
                icon: const Icon(Icons.add),
                onPressed: _addItem,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'Teslim edilecek demirbaşlar (${selected.length})',
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        if (selected.isEmpty)
          Text('Henüz demirbaş eklenmedi.', style: theme.textTheme.bodySmall)
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final String item in selected)
                InputChip(
                  label: Text(item),
                  deleteButtonTooltipMessage: 'Kaldır',
                  onDeleted: () => widget.controller.toggleInventoryItem(item),
                ),
            ],
          ),
      ],
    );
  }
}
