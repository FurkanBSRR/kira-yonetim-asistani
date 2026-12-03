import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../domain/rent_increase.dart';

/// TBK m. 344 kapsamında TÜFE 12 aylık ortalamasına göre kira zam hesaplayıcısı.
class RentCalculatorScreen extends StatefulWidget {
  const RentCalculatorScreen({
    super.key,
    this.initialRent,
    this.contractStartDate,
  });

  /// Varsayılan olarak doldurulacak mevcut aylık kira tutarı (₺).
  final double? initialRent;

  /// Sözleşme başlangıç tarihi; verilirse bir sonraki artış tarihi gösterilir.
  final DateTime? contractStartDate;

  /// Zorunlu mevzuat bilgilendirme metni.
  static const String legalInfoText =
      'Konut kiralarında kira artışı yılda bir kez yapılabilir. Artış oranı, '
      'bir önceki kira yılının TÜFE 12 aylık ortalamasını geçemez '
      '(Türk Borçlar Kanunu m. 344). Güncel oranı TÜİK\'in resmi sitesinden '
      'kontrol edin.';

  @override
  State<RentCalculatorScreen> createState() => _RentCalculatorScreenState();
}

class _RentCalculatorScreenState extends State<RentCalculatorScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _rentController = TextEditingController(
    text: widget.initialRent != null && widget.initialRent! > 0
        ? Formatters.amountInput(widget.initialRent!)
        : '',
  );
  final TextEditingController _cpiController = TextEditingController();
  final TextEditingController _desiredController = TextEditingController();

  RentIncreaseResult? _result;

  @override
  void dispose() {
    _rentController.dispose();
    _cpiController.dispose();
    _desiredController.dispose();
    super.dispose();
  }

  static double? _parseRent(String? raw) {
    if (raw == null) return null;
    final String cleaned = raw.replaceAll(RegExp(r'[\s₺]'), '');
    if (cleaned.isEmpty) return null;

    if (cleaned.contains(',')) {
      final String normalized = cleaned
          .replaceAll('.', '')
          .replaceAll(',', '.');
      return double.tryParse(normalized);
    }

    if (RegExp(r'^-?\d{1,3}(\.\d{3})+$').hasMatch(cleaned)) {
      return double.tryParse(cleaned.replaceAll('.', ''));
    }

    return double.tryParse(cleaned);
  }

  static double? _parseRate(String? raw) {
    if (raw == null) return null;
    final String cleaned = raw
        .replaceAll(RegExp(r'[\s%]'), '')
        .replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  static String _formatRate(double rate) {
    if (rate == rate.truncateToDouble()) {
      return '%${rate.toInt()}';
    }
    final String fixed = rate
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '')
        .replaceAll('.', ',');
    return '%$fixed';
  }

  String? _validateRent(String? value) {
    final String trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Mevcut aylık kira zorunludur.';
    }
    final double? parsed = _parseRent(trimmed);
    if (parsed == null) {
      return 'Geçerli bir kira tutarı girin.';
    }
    if (parsed <= 0) {
      return "Mevcut aylık kira 0'dan büyük olmalıdır.";
    }
    return null;
  }

  String? _validateCpi(String? value) {
    final String trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'TÜFE 12 aylık ortalaması zorunludur.';
    }
    final double? parsed = _parseRate(trimmed);
    if (parsed == null) {
      return 'Geçerli bir oran girin (ör. 48,5).';
    }
    if (parsed < 0 || parsed > RentIncreaseCalculator.maxRatePercent) {
      return 'TÜFE 12 aylık ortalaması %0 ile %1000 arasında olmalıdır.';
    }
    return null;
  }

  String? _validateDesired(String? value) {
    final String trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;

    final double? parsed = _parseRate(trimmed);
    if (parsed == null) {
      return 'Geçerli bir oran girin (ör. 35).';
    }
    if (parsed < 0 || parsed > RentIncreaseCalculator.maxRatePercent) {
      return 'İstenen artış oranı %0 ile %1000 arasında olmalıdır.';
    }
    return null;
  }

  void _recalculate() {
    final double? rent = _parseRent(_rentController.text);
    final double? cpi = _parseRate(_cpiController.text);
    final String desiredRaw = _desiredController.text.trim();

    double? desired;
    if (desiredRaw.isNotEmpty) {
      desired = _parseRate(desiredRaw);
      if (desired == null) {
        setState(() => _result = null);
        return;
      }
    }

    if (rent == null || cpi == null) {
      setState(() => _result = null);
      return;
    }

    try {
      final RentIncreaseResult calculated = RentIncreaseCalculator.calculate(
        currentMonthlyRent: rent,
        cpiAverageRate: cpi,
        desiredIncreaseRate: desired,
        contractStartDate: widget.contractStartDate,
      );
      setState(() => _result = calculated);
    } on RentIncreaseException {
      setState(() => _result = null);
    }
  }

  /// Klavyedeki "Bitti" tuşu: klavyeyi kapatır, alanları doğrular.
  void _onSubmit() {
    FocusScope.of(context).unfocus();
    _formKey.currentState?.validate();
    _recalculate();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final DateTime? nextIncrease = widget.contractStartDate == null
        ? null
        : RentIncreaseCalculator.nextIncreaseDate(widget.contractStartDate!);
    final RentIncreaseResult? result = _result;

    return Scaffold(
      appBar: AppBar(title: const Text('Kira Zam Hesaplayıcısı')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (nextIncrease != null) ...[
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.event_repeat_outlined,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Bir sonraki artış tarihi',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        Text(
                          Formatters.date(nextIncrease),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              TextFormField(
                key: const Key('calc_rent'),
                controller: _rentController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                decoration: const InputDecoration(
                  labelText: 'Mevcut Aylık Kira',
                  suffixText: '₺',
                  prefixIcon: Icon(Icons.payments_outlined),
                ),
                validator: _validateRent,
                onChanged: (_) => _recalculate(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('calc_cpi'),
                controller: _cpiController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                decoration: const InputDecoration(
                  labelText: 'TÜFE 12 Aylık Ortalaması',
                  suffixText: '%',
                  prefixIcon: Icon(Icons.trending_up_outlined),
                ),
                validator: _validateCpi,
                onChanged: (_) => _recalculate(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('calc_desired'),
                controller: _desiredController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.done,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                decoration: const InputDecoration(
                  labelText: 'İstenen Artış Oranı (İsteğe Bağlı)',
                  suffixText: '%',
                  prefixIcon: Icon(Icons.tune_outlined),
                ),
                validator: _validateDesired,
                onChanged: (_) => _recalculate(),
                onFieldSubmitted: (_) => _onSubmit(),
              ),
              const SizedBox(height: 8),
              // Ayrı bir "Hesapla" butonu yok: sonuç yazdıkça güncellenir.
              Text(
                result == null
                    ? 'Kira ve TÜFE oranını girin; sonuç yazdıkça hesaplanır.'
                    : 'Sonuç yazdıkça güncellenir.',
                key: const Key('calc_hint'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (result != null) ...[
                const SizedBox(height: 16),
                _ResultCard(
                  key: const Key('calc_result'),
                  result: result,
                  formattedAppliedRate: _formatRate(result.appliedIncreaseRate),
                  formattedCpiRate: _formatRate(result.cpiAverageRate),
                  formattedDesiredRate: result.desiredIncreaseRate == null
                      ? null
                      : _formatRate(result.desiredIncreaseRate!),
                ),
              ],
              const SizedBox(height: 16),
              Card(
                margin: EdgeInsets.zero,
                color: colorScheme.secondaryContainer.withValues(alpha: 0.45),
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: colorScheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          RentCalculatorScreen.legalInfoText,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    super.key,
    required this.result,
    required this.formattedAppliedRate,
    required this.formattedCpiRate,
    this.formattedDesiredRate,
  });

  final RentIncreaseResult result;
  final String formattedAppliedRate;
  final String formattedCpiRate;
  final String? formattedDesiredRate;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Hesaplama Sonucu',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Dar ekranda (360 px) taşmaması için esnek.
                Flexible(
                  child: Chip(
                    label: Text(
                      'Uygulanan: $formattedAppliedRate',
                      overflow: TextOverflow.ellipsis,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            _ResultRow(
              label: 'Yeni Aylık Kira',
              value: Formatters.currency(result.newMonthlyRent),
              emphasize: true,
            ),
            const SizedBox(height: 8),
            _ResultRow(
              label: 'Artış Tutarı',
              value: Formatters.currency(result.increaseAmount),
            ),
            const SizedBox(height: 8),
            _ResultRow(
              label: 'Yeni Yıllık Kira',
              value: Formatters.currency(result.newYearlyRent),
            ),
            if (result.exceedsLegalLimit) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'İstenen artış oranı ($formattedDesiredRate), yasal '
                        'üst sınır olan TÜFE 12 aylık ortalamasını '
                        '($formattedCpiRate) aşıyor. Yeni kira bedeli yasal '
                        'üst sınırla sınırlandırılmıştır.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onErrorContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextStyle? valueStyle = emphasize
        ? theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          )
        : theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
        const SizedBox(width: 12),
        // Büyük tutarlar dar ekranda alt satıra kayabilsin.
        Flexible(
          child: Text(value, style: valueStyle, textAlign: TextAlign.end),
        ),
      ],
    );
  }
}
