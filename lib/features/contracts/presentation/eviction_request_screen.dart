import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/contract_repository.dart';
import '../data/eviction_repository.dart';
import '../domain/contract.dart';
import '../domain/eviction_commitment.dart';
import '../providers/eviction_providers.dart';
import 'signature_pad_screen.dart';
import 'widgets/objection_dialog.dart';

/// Ev sahibinin tahliye taahhütnamesi talep ekranı (aktif sözleşme).
///
/// Ev sahibi tahliye tarihini belirler, taahhütnameyi imzalar ve kiracıya
/// gönderir. Kiracı itiraz ettiyse ([existing] `objected`) itiraz notu
/// gösterilir; ev sahibi tarihi düzeltip yeniden imzalayarak gönderir (her
/// sürüm iki tarafça baştan imzalanır). Başarılı olursa ekran güncel
/// [EvictionCommitment] ile kapanır.
class EvictionRequestScreen extends ConsumerStatefulWidget {
  const EvictionRequestScreen({
    super.key,
    required this.contract,
    this.existing,
  });

  final Contract contract;

  /// Mevcut kayıt (itiraz edilmiş veya iptal edilmiş talep); yoksa `null`.
  final EvictionCommitment? existing;

  @override
  ConsumerState<EvictionRequestScreen> createState() =>
      _EvictionRequestScreenState();
}

class _EvictionRequestScreenState extends ConsumerState<EvictionRequestScreen> {
  late DateTime _evictionDate = _initialEvictionDate();

  Contract get _contract => widget.contract;

  bool get _isResend => widget.existing?.status == EvictionStatus.objected;

  /// Varsayılan: itirazda önceki tarih, yoksa sözleşme bitişi. Bitiş geçmişte
  /// kaldıysa yarın.
  DateTime _initialEvictionDate() {
    final DateTime tomorrow = dateOnly(DateTime.now())
        .add(const Duration(days: 1));
    final DateTime preferred = dateOnly(
      _isResend ? widget.existing!.evictionDate : _contract.endDate,
    );
    return preferred.isBefore(tomorrow) ? tomorrow : preferred;
  }

  String? _validationError(AppUser user) {
    try {
      checkCanRequestEviction(
        _contract,
        existing: widget.existing,
        userId: user.id,
        evictionDate: _evictionDate,
      );
      return null;
    } on ContractException catch (e) {
      return e.message;
    }
  }

  Future<void> _pickEvictionDate() async {
    final DateTime first = dateOnly(DateTime.now())
        .add(const Duration(days: 1));
    final DateTime? picked = await showDatePicker(
      context: context,
      helpText: 'Tahliye tarihi',
      initialDate: _evictionDate.isBefore(first) ? first : _evictionDate,
      firstDate: first,
      lastDate: DateTime(first.year + 20),
    );
    if (picked != null) setState(() => _evictionDate = dateOnly(picked));
  }

  /// İmza ekranını açar; ev sahibi imzalayınca talep gönderilir.
  Future<void> _signAndSend() async {
    final DateTime evictionDate = _evictionDate;
    final EvictionCommitment? saved = await Navigator.of(context).push(
      MaterialPageRoute<EvictionCommitment>(
        builder: (_) => SignaturePadScreen<EvictionCommitment>(
          title: 'Taahhütnameyi İmzala',
          headline: _contract.propertyAddress,
          description:
              'Talebi göndermeden önce taahhütnameyi imzalayın. Kiracı '
              'imzaladığında belge tamamlanır; itiraz ederse düzenleyip '
              'yeniden imzalayarak gönderebilirsiniz.',
          acceptLabel:
              'Tahliye tarihi ${Formatters.date(evictionDate)} olan '
              'taahhütnameyi onaylıyor ve kiracıya gönderiyorum.',
          errorFallback: 'Talep gönderilemedi. Lütfen tekrar deneyin.',
          onSave: (pngBytes) => ref
              .read(evictionActionsProvider.notifier)
              .request(
                contract: _contract,
                existing: widget.existing,
                evictionDate: evictionDate,
                pngBytes: pngBytes,
              ),
        ),
      ),
    );
    if (saved != null && mounted) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    // autoDispose işlem provider'ı kayıt sürerken kapanmasın diye dinlenir.
    final bool isBusy = ref.watch(evictionActionsProvider).isLoading;
    final AppUser? user = ref.watch(authStateChangesProvider).value;
    final ThemeData theme = Theme.of(context);
    final EvictionCommitment? existing = widget.existing;
    final String? error = user == null
        ? 'Oturum bulunamadı. Lütfen tekrar giriş yapın.'
        : _validationError(user);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isResend ? 'Talebi Yeniden Gönder' : 'Taahhütname Talebi'),
      ),
      body: SafeArea(
        child: ListView(
          key: const Key('eviction_request_form'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (_isResend && existing!.objection != null) ...[
              ObjectionNote(
                key: const Key('eviction_request_objection'),
                title: 'Kiracının itirazı',
                objection: existing.objection!,
                objectedAt: existing.objectedAt,
              ),
              const SizedBox(height: 16),
            ],
            Text(
              'Tahliye taahhütnamesi isteğe bağlıdır. Kiracı talebinizi '
              'okuyup imzalarsa taahhüt tamamlanır; uygun bulmazsa itiraz '
              'edebilir. Tahliye tarihini siz belirlersiniz, kiracı '
              'değiştiremez.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Text(_contract.propertyAddress, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Kiracı: ${Formatters.orMissing(_contract.tenantName)} • '
              'Sözleşme bitişi: ${Formatters.date(_contract.endDate)}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Material(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                key: const Key('eviction_request_date'),
                onTap: isBusy ? null : _pickEvictionDate,
                leading: Icon(
                  Icons.event_busy_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: const Text('Tahliye tarihi'),
                subtitle: const Text('Kiracının taşınmazı boşaltacağı gün.'),
                trailing: Text(
                  Formatters.date(_evictionDate),
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Kiracının imzalayacağı metin',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  EvictionCommitment.statement(
                    propertyAddress: _contract.propertyAddress,
                    evictionDate: _evictionDate,
                    landlordName: _contract.landlordName,
                  ),
                  key: const Key('eviction_request_statement'),
                ),
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(
                error,
                key: const Key('eviction_request_error'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('eviction_request_send'),
              onPressed: error != null || isBusy ? null : _signAndSend,
              icon: isBusy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.draw_outlined),
              label: Text(
                _isResend ? 'İmzala ve Yeniden Gönder' : 'İmzala ve Gönder',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
