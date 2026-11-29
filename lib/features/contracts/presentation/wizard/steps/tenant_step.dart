import 'package:material_ui/material_ui.dart';

import '../../../../../core/utils/validators.dart';
import '../../../domain/contract.dart';
import '../../../providers/contract_providers.dart';
import 'wizard_step_layout.dart';

/// Adım 2: Kiracının e-posta adresi.
class TenantStep extends StatefulWidget {
  const TenantStep({
    super.key,
    required this.formKey,
    required this.state,
    required this.controller,
    required this.landlordEmail,
  });

  final GlobalKey<FormState> formKey;
  final ContractWizardState state;
  final ContractWizardController controller;

  /// Ev sahibi kendi e-postasını kiracı olarak giremez.
  final String landlordEmail;

  @override
  State<TenantStep> createState() => _TenantStepState();
}

class _TenantStepState extends State<TenantStep> {
  late final TextEditingController _emailController = TextEditingController(
    text: widget.state.tenantEmail,
  );

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  String? _validate(String? value) {
    final String? emailError = Validators.email(value);
    if (emailError != null) return emailError;
    if (Contract.normalizeEmail(value!) ==
        Contract.normalizeEmail(widget.landlordEmail)) {
      return 'Kendi e-posta adresinizi kiracı olarak giremezsiniz.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return WizardStepLayout(
      formKey: widget.formKey,
      description:
          'Sözleşmenin gönderileceği kiracının e-posta adresini girin.',
      children: [
        TextFormField(
          key: const Key('wizard_tenant_email'),
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Kiracının E-postası',
            prefixIcon: Icon(Icons.email_outlined),
          ),
          validator: _validate,
          onChanged: (value) =>
              widget.controller.edit((s) => s.copyWith(tenantEmail: value)),
        ),
        const SizedBox(height: 16),
        const WizardInfoNote(
          text:
              'Kiracı bu e-posta adresiyle uygulamaya giriş yaptığında, '
              'kiracıya gönderdiğiniz sözleşmeyi görüp inceleyebilecek. '
              'Taslaklar kiracıya görünmez.',
        ),
      ],
    );
  }
}
