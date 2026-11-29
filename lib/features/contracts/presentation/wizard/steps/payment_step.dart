import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/utils/formatters.dart';
import '../../../../../core/utils/validators.dart';
import '../../../domain/contract.dart';
import '../../../providers/contract_providers.dart';
import 'wizard_step_layout.dart';

/// Adım 3: Aylık kira, depozito, IBAN, ödeme yöntemi ve ödeme günü.
class PaymentStep extends StatefulWidget {
  const PaymentStep({
    super.key,
    required this.formKey,
    required this.state,
    required this.controller,
  });

  final GlobalKey<FormState> formKey;
  final ContractWizardState state;
  final ContractWizardController controller;

  @override
  State<PaymentStep> createState() => _PaymentStepState();
}

class _PaymentStepState extends State<PaymentStep> {
  final GlobalKey<FormFieldState<String>> _depositFieldKey =
      GlobalKey<FormFieldState<String>>();

  late final TextEditingController _rentController = TextEditingController(
    text: _initialAmount(widget.state.monthlyRent),
  );
  late final TextEditingController _depositController = TextEditingController(
    text: _initialAmount(widget.state.depositAmount),
  );
  late final TextEditingController _ibanController = TextEditingController(
    text: widget.state.landlordIban.isEmpty
        ? ''
        : Formatters.iban(widget.state.landlordIban),
  );
  late final TextEditingController _paymentDayController =
      TextEditingController(text: widget.state.paymentDay?.toString() ?? '');

  static String _initialAmount(double? value) =>
      value == null ? '' : Formatters.amountInput(value);

  @override
  void dispose() {
    _rentController.dispose();
    _depositController.dispose();
    _ibanController.dispose();
    _paymentDayController.dispose();
    super.dispose();
  }

  void _onRentChanged(String value) {
    widget.controller.edit(
      (s) => s.copyWith(monthlyRent: Formatters.parseAmount(value)),
    );
    // Kira değişince depozito sınırı da değişir; depozito doluysa yeniden
    // doğrula ki uyarı anında güncellensin.
    if (_depositController.text.isNotEmpty) {
      _depositFieldKey.currentState?.validate();
    }
  }

  @override
  Widget build(BuildContext context) {
    final double? monthlyRent = widget.state.monthlyRent;
    final double? yearlyRent = widget.state.yearlyRent;

    return WizardStepLayout(
      formKey: widget.formKey,
      description: 'Kira bedelini, depozitoyu ve ödeme bilgilerini girin.',
      children: [
        TextFormField(
          key: const Key('wizard_monthly_rent'),
          controller: _rentController,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          inputFormatters: [ThousandsSeparatorInputFormatter()],
          decoration: const InputDecoration(
            labelText: 'Aylık Kira',
            suffixText: '₺',
            prefixIcon: Icon(Icons.payments_outlined),
          ),
          validator: (v) => Validators.amount(v, fieldName: 'Aylık kira'),
          onChanged: _onRentChanged,
        ),
        const SizedBox(height: 16),
        InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Yıllık Kira (otomatik hesaplanır)',
            prefixIcon: Icon(Icons.calculate_outlined),
            filled: false,
          ),
          child: Text(
            yearlyRent == null ? '—' : Formatters.currency(yearlyRent),
            key: const Key('wizard_yearly_rent'),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: _depositFieldKey,
          controller: _depositController,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          inputFormatters: [ThousandsSeparatorInputFormatter()],
          decoration: InputDecoration(
            labelText: 'Depozito',
            suffixText: '₺',
            prefixIcon: const Icon(Icons.savings_outlined),
            helperText: monthlyRent == null
                ? 'En fazla 3 aylık kira bedeli'
                : 'En fazla ${Formatters.currency(monthlyRent * Validators.maxDepositMonths)} '
                      '(3 aylık kira)',
            errorMaxLines: 3,
          ),
          validator: (v) => Validators.deposit(
            v,
            monthlyRent: Formatters.parseAmount(_rentController.text),
          ),
          onChanged: (value) => widget.controller.edit(
            (s) => s.copyWith(depositAmount: Formatters.parseAmount(value)),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: const Key('wizard_iban'),
          controller: _ibanController,
          keyboardType: TextInputType.text,
          textCapitalization: TextCapitalization.characters,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          inputFormatters: [IbanInputFormatter()],
          decoration: const InputDecoration(
            labelText: 'Ev Sahibinin IBAN Numarası',
            hintText: 'TR00 0000 0000 0000 0000 0000 00',
            prefixIcon: Icon(Icons.account_balance_outlined),
          ),
          validator: Validators.iban,
          onChanged: (value) => widget.controller.edit(
            (s) => s.copyWith(landlordIban: Validators.normalizeIban(value)),
          ),
        ),
        const SizedBox(height: 20),
        Text('Ödeme Yöntemi', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<PaymentMethod>(
          key: const Key('wizard_payment_method'),
          segments: [
            for (final PaymentMethod method in PaymentMethod.values)
              ButtonSegment(value: method, label: Text(method.label)),
          ],
          selected: {widget.state.paymentMethod},
          onSelectionChanged: (selection) => widget.controller.edit(
            (s) => s.copyWith(paymentMethod: selection.first),
          ),
        ),
        const SizedBox(height: 20),
        TextFormField(
          key: const Key('wizard_payment_day'),
          controller: _paymentDayController,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
          decoration: const InputDecoration(
            labelText: 'Ödeme Günü',
            helperText: 'Kiranın her ay ödeneceği gün (1–28)',
            prefixIcon: Icon(Icons.event_repeat_outlined),
          ),
          validator: Validators.paymentDay,
          onChanged: (value) => widget.controller.edit(
            (s) => s.copyWith(paymentDay: int.tryParse(value)),
          ),
        ),
      ],
    );
  }
}
