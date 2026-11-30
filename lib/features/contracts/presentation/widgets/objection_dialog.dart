import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/formatters.dart';
import '../../data/contract_repository.dart';

/// Kiracının itiraz notunu yazdığı pencere. Gönderilirse kırpılmış notu,
/// vazgeçilirse `null` döndürür. Not `validateObjection` ile doğrulanır
/// (en az 10, en fazla 500 karakter).
Future<String?> showObjectionDialog(
  BuildContext context, {
  required String title,
  required String description,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ObjectionDialog(title: title, description: description),
  );
}

class _ObjectionDialog extends StatefulWidget {
  const _ObjectionDialog({required this.title, required this.description});

  final String title;
  final String description;

  @override
  State<_ObjectionDialog> createState() => _ObjectionDialogState();
}

class _ObjectionDialogState extends State<_ObjectionDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.description),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('objection_field'),
              controller: _controller,
              autofocus: true,
              minLines: 3,
              maxLines: 6,
              maxLength: maxObjectionLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'İtiraz notunuz',
                hintText: 'Örn. Depozito tutarı konuştuğumuzdan yüksek.',
                alignLabelWithHint: true,
              ),
              validator: validateObjection,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          key: const Key('objection_submit'),
          onPressed: _submit,
          child: const Text('İtirazı Gönder'),
        ),
      ],
    );
  }
}

/// Ev sahibine gösterilen itiraz notu kutusu. Uzun notlar kısaltılır;
/// dokununca tamamı açılır.
class ObjectionNote extends StatelessWidget {
  const ObjectionNote({
    super.key,
    required this.title,
    required this.objection,
    this.objectedAt,
  });

  final String title;
  final String objection;
  final DateTime? objectedAt;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final DateTime? at = objectedAt;

    return Material(
      color: scheme.errorContainer.withValues(alpha: 0.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.error.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(child: Text(objection)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Kapat'),
              ),
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.feedback_outlined, color: scheme.error),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      at == null
                          ? title
                          : '$title (${Formatters.dateTime(at)})',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.error,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      objection,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
