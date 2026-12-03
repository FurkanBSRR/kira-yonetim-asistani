import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/signature_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../auth/domain/app_user.dart';
import '../domain/contract.dart';
import '../domain/contract_reminders.dart';
import '../domain/eviction_commitment.dart';
import '../providers/contract_providers.dart';
import '../pdf/contract_pdf.dart';
import '../pdf/eviction_pdf.dart';
import '../providers/eviction_providers.dart';
import '../providers/pdf_providers.dart';
import '../data/eviction_repository.dart';
import '../../calculator/presentation/rent_calculator_screen.dart';
import '../../payments/presentation/payments_screen.dart';
import 'eviction_commitment_screen.dart';
import 'eviction_request_screen.dart';
import 'pdf_preview_screen.dart';
import 'signature_screen.dart';
import 'widgets/contract_card.dart';
import 'widgets/objection_dialog.dart';
import 'widgets/signature_image.dart';

/// Sözleşme detay / inceleme ekranı (ev sahibi ve kiracı için).
///
/// Tüm maddeleri, demirbaşları, özel şartları ve imza durumunu gösterir.
/// Alttaki işlem butonu role ve sözleşme durumuna göre değişir:
/// - Kiracı, henüz imzalamadı → "Sözleşmeyi İmzala"
/// - Ev sahibi, kiracı imzaladı → "İmzala ve Onayla"
/// - Ev sahibi, kiracı imzalamadı → "Geri Çek" (taslağa döndürür)
/// - Aktif → kilitli bilgisi
class ContractDetailScreen extends ConsumerWidget {
  const ContractDetailScreen({
    super.key,
    required this.contractId,
    required this.viewerRole,
  });

  final String contractId;

  /// Ana ekranda açık olan görünüm (Ev Sahibi / Kiracı).
  final UserRole viewerRole;

  bool get _isLandlordView => viewerRole == UserRole.landlord;

  Future<void> _openSignature(
    BuildContext context,
    Contract contract,
    SignatureSigner signer,
  ) async {
    final Contract? signed = await Navigator.of(context).push(
      MaterialPageRoute<Contract>(
        builder: (_) => SignatureScreen(contract: contract, signer: signer),
      ),
    );
    if (signed == null || !context.mounted) return;

    final String message = signed.status == ContractStatus.active
        ? 'Sözleşme imzalandı. Artık aktif ve düzenlemeye kilitli.'
        : 'Sözleşmeyi imzaladınız. Ev sahibinin imzası bekleniyor.';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _withdraw(
    BuildContext context,
    WidgetRef ref,
    Contract contract,
  ) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Sözleşmeyi geri çek'),
            content: const Text(
              'Sözleşme taslağa dönecek ve kiracı artık göremeyecek. '
              'Düzenledikten sonra yeniden gönderebilirsiniz.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                key: const Key('detail_withdraw_confirm'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Geri Çek'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !context.mounted) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(contractActionsProvider.notifier)
          .withdrawToDraft(contract);
      if (!context.mounted) return;
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Sözleşme taslağa geri çekildi. Düzenlemek için dokunun.',
            ),
          ),
        );
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              contractErrorMessage(
                error,
                fallback: 'Sözleşme geri çekilemedi. Lütfen tekrar deneyin.',
              ),
            ),
          ),
        );
    }
  }

  /// Kiracı itirazı: not ev sahibine iletilir, sözleşme taslağa döner ve
  /// kiracının listesinden çıkar; bu yüzden ekran kapanır.
  Future<void> _objectToContract(
    BuildContext context,
    WidgetRef ref,
    Contract contract,
  ) async {
    final String? objection = await showObjectionDialog(
      context,
      title: 'Sözleşmeye itiraz et',
      description:
          'Neye itiraz ettiğinizi yazın (ör. kira bedeli, depozito, bir özel '
          'şart). Notunuz ev sahibine iletilir; sözleşme düzeltilip size '
          'yeniden gönderilebilir.',
    );
    if (objection == null || !context.mounted) return;

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(contractActionsProvider.notifier)
          .objectToContract(contract, objection);
      if (!context.mounted) return;
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'İtirazınız ev sahibine iletildi. Sözleşme düzeltilip size '
              'yeniden gönderildiğinde burada görünecek.',
            ),
          ),
        );
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              contractErrorMessage(
                error,
                fallback: 'İtiraz gönderilemedi. Lütfen tekrar deneyin.',
              ),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Contract?> contract = ref.watch(
      contractByIdProvider(contractId),
    );
    final bool isBusy = ref.watch(contractActionsProvider).isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sözleşme Detayı'),
        actions: [
          if (contract.value case final Contract value?)
            IconButton(
              key: const Key('detail_pdf'),
              tooltip: 'Sözleşme PDF',
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PdfPreviewScreen(
                    title: 'Kira Sözleşmesi',
                    fileName: ContractPdf.fileName(value),
                    generate: () =>
                        ContractPdf.build(ref.read(pdfServiceProvider), value),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: contract.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _CenteredMessage(
          message: contractErrorMessage(
            error,
            fallback: 'Sözleşme yüklenemedi. Lütfen tekrar deneyin.',
          ),
        ),
        data: (value) => value == null
            ? const _CenteredMessage(message: 'Sözleşme bulunamadı.')
            : _ContractDetailBody(
                contract: value,
                isLandlordView: _isLandlordView,
              ),
      ),
      bottomNavigationBar: switch (contract.value) {
        final Contract value? => _ActionBar(
          contract: value,
          isLandlordView: _isLandlordView,
          isBusy: isBusy,
          onSign: (signer) => _openSignature(context, value, signer),
          onWithdraw: () => _withdraw(context, ref, value),
          onObject: () => _objectToContract(context, ref, value),
        ),
        null => null,
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Gövde
// -----------------------------------------------------------------------------

class _ContractDetailBody extends StatelessWidget {
  const _ContractDetailBody({
    required this.contract,
    required this.isLandlordView,
  });

  final Contract contract;
  final bool isLandlordView;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final int months = Formatters.monthsBetween(
      contract.startDate,
      contract.endDate,
    );

    return ListView(
      key: const Key('detail_list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            ContractStatusChip(status: contract.status),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                contract.propertyType.label,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(contract.propertyAddress, style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        _StatusBanner(contract: contract, isLandlordView: isLandlordView),
        _Section(
          title: 'Mülk Bilgileri',
          icon: Icons.home_outlined,
          children: [
            _Field('Adres', contract.propertyAddress),
            _Field('Mülk türü', contract.propertyType.label),
            _Field('DASK poliçe no', contract.daskPolicyNo ?? 'Belirtilmedi'),
          ],
        ),
        _Section(
          key: const Key('detail_landlord'),
          title: 'Ev Sahibi',
          icon: Icons.home_work_outlined,
          children: [
            _Field('Ad Soyad', Formatters.orMissing(contract.landlordName)),
            _Field('TC Kimlik No', Formatters.maskTcNo(contract.landlordTcNo)),
            _Field('Telefon', Formatters.orMissing(contract.landlordPhone)),
          ],
        ),
        _Section(
          key: const Key('detail_tenant'),
          title: 'Kiracı',
          icon: Icons.person_outline,
          children: [
            // Kiracının ad/TC/telefonu imza anında kopyalanır.
            if (contract.isTenantSigned) ...[
              _Field('Ad Soyad', Formatters.orMissing(contract.tenantName)),
              _Field('TC Kimlik No', Formatters.maskTcNo(contract.tenantTcNo)),
              _Field('Telefon', Formatters.orMissing(contract.tenantPhone)),
            ],
            _Field('E-posta', contract.tenantEmail),
            if (!contract.isTenantSigned)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: _EmptyNote(
                  'Ad, TC kimlik no ve telefon imza sonrası görünecek.',
                ),
              ),
          ],
        ),
        _Section(
          title: 'Ödeme Bilgileri',
          icon: Icons.payments_outlined,
          children: [
            _Field('Aylık kira', Formatters.currency(contract.monthlyRent)),
            _Field('Yıllık kira', Formatters.currency(contract.yearlyRent)),
            _Field('Depozito', Formatters.currency(contract.depositAmount)),
            _Field('Ödeme yöntemi', contract.paymentMethod.label),
            _Field('Ödeme günü', 'Her ayın ${contract.paymentDay}. günü'),
            _Field(
              'Ev sahibi IBAN',
              Formatters.iban(contract.landlordIban),
              selectable: true,
            ),
          ],
        ),
        _Section(
          title: 'Sözleşme Süresi',
          icon: Icons.date_range_outlined,
          children: [
            _Field('Başlangıç', Formatters.date(contract.startDate)),
            _Field('Bitiş', Formatters.date(contract.endDate)),
            _Field('Süre', '$months ay'),
            if (contract.status == ContractStatus.active) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const Key('detail_calculator'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => RentCalculatorScreen(
                        initialRent: contract.monthlyRent,
                        contractStartDate: contract.startDate,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.calculate_outlined),
                  label: const Text('Kira Artışını Hesapla'),
                ),
              ),
            ],
            if (!isLandlordView &&
                contract.status == ContractStatus.active) ...[
              const SizedBox(height: 8),
              Container(
                key: const Key('detail_notice_rule'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 20,
                      color: theme.colorScheme.secondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tenantNoticeRuleText(contract),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        _Section(
          title: 'Demirbaşlar',
          icon: Icons.chair_outlined,
          children: [
            if (contract.inventoryList.isEmpty)
              const _EmptyNote('Demirbaş eklenmedi.')
            else
              for (final String item in contract.inventoryList)
                _ListItem(marker: '•', text: item),
          ],
        ),
        _Section(
          title: 'Özel Şartlar',
          icon: Icons.gavel_outlined,
          children: [
            if (contract.specialTerms.isEmpty)
              const _EmptyNote('Özel şart eklenmedi.')
            else
              for (int i = 0; i < contract.specialTerms.length; i++)
                _ListItem(marker: '${i + 1}.', text: contract.specialTerms[i]),
          ],
        ),
        _Section(
          key: const Key('detail_signatures'),
          title: 'İmzalar',
          icon: Icons.draw_outlined,
          children: [
            _SignatureTile(
              key: const Key('detail_signature_tenant'),
              title: '1. Kiracı',
              signUrl: contract.tenantSignUrl,
              signedAt: contract.tenantSignedAt,
            ),
            const SizedBox(height: 12),
            _SignatureTile(
              key: const Key('detail_signature_landlord'),
              title: '2. Ev Sahibi',
              signUrl: contract.landlordSignUrl,
              signedAt: contract.landlordSignedAt,
            ),
          ],
        ),
        if (contract.status == ContractStatus.active ||
            contract.status == ContractStatus.expired) ...[
          _Section(
            key: const Key('detail_payments'),
            title: 'Kira Ödemeleri',
            icon: Icons.receipt_long_outlined,
            children: [
              _EmptyNote(
                isLandlordView
                    ? 'Aylık kira dekontlarını inceleyin, elden alınan '
                          'kirayı işaretleyin.'
                    : 'Aylık kiralarınızı takip edin ve dekont yükleyin.',
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                key: const Key('detail_payments_open'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PaymentsScreen(
                      contractId: contract.id,
                      viewerRole: isLandlordView
                          ? UserRole.landlord
                          : UserRole.tenant,
                    ),
                  ),
                ),
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Ödemeleri Aç'),
              ),
            ],
          ),
          _EvictionSection(contract: contract, isLandlordView: isLandlordView),
        ],
      ],
    );
  }
}

/// Tahliye taahhütnamesi bölümü (aktif ve süresi dolmuş sözleşmeler).
///
/// Taahhütname isteğe bağlıdır; ev sahibi talep eder, kiracı imzalar veya
/// itiraz eder. Bölüm, role ve talebin durumuna göre bilgi ve butonlar
/// gösterir.
class _EvictionSection extends ConsumerWidget {
  const _EvictionSection({
    required this.contract,
    required this.isLandlordView,
  });

  final Contract contract;
  final bool isLandlordView;

  void _showSnack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openRequest(
    BuildContext context,
    EvictionCommitment? existing,
  ) async {
    final EvictionCommitment? saved = await Navigator.of(context).push(
      MaterialPageRoute<EvictionCommitment>(
        builder: (_) =>
            EvictionRequestScreen(contract: contract, existing: existing),
      ),
    );
    if (saved == null || !context.mounted) return;
    _showSnack(context, 'Tahliye taahhütnamesi talebi kiracıya gönderildi.');
  }

  Future<void> _openReview(
    BuildContext context,
    EvictionCommitment commitment,
  ) async {
    final EvictionCommitment? updated = await Navigator.of(context).push(
      MaterialPageRoute<EvictionCommitment>(
        builder: (_) => EvictionCommitmentScreen(
          contract: contract,
          commitment: commitment,
        ),
      ),
    );
    if (updated == null || !context.mounted) return;
    _showSnack(
      context,
      updated.isSigned
          ? 'Tahliye taahhütnamesini imzaladınız.'
          : 'İtirazınız ev sahibine iletildi.',
    );
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Talebi iptal et'),
            content: const Text(
              'Kiracıya gönderilen tahliye taahhütnamesi talebi iptal '
              'edilecek. Dilerseniz daha sonra yeni bir talep '
              'gönderebilirsiniz.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                key: const Key('detail_eviction_cancel_confirm'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('İptal Et'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(evictionActionsProvider.notifier).cancel(contract);
      if (context.mounted) _showSnack(context, 'Talep iptal edildi.');
    } catch (error) {
      if (!context.mounted) return;
      _showSnack(
        context,
        contractErrorMessage(
          error,
          fallback: 'Talep iptal edilemedi. Lütfen tekrar deneyin.',
        ),
      );
    }
  }

  void _openPdf(BuildContext context, WidgetRef ref, EvictionCommitment value) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfPreviewScreen(
          title: 'Tahliye Taahhütnamesi',
          fileName: EvictionPdf.fileName(contract),
          generate: () =>
              EvictionPdf.build(ref.read(pdfServiceProvider), contract, value),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<EvictionCommitment?> commitment = ref.watch(
      evictionCommitmentProvider(contract.id),
    );
    // autoDispose işlem provider'ı iptal sürerken kapanmasın diye dinlenir.
    final bool isBusy = ref.watch(evictionActionsProvider).isLoading;

    return _Section(
      key: const Key('detail_eviction'),
      title: 'Tahliye Taahhütnamesi',
      icon: Icons.assignment_turned_in_outlined,
      children: commitment.when(
        loading: () => const [
          Padding(
            padding: EdgeInsets.all(8),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
        error: (error, _) => [
          _EmptyNote(
            contractErrorMessage(
              error,
              fallback: 'Taahhütname yüklenemedi. Lütfen tekrar deneyin.',
            ),
          ),
        ],
        data: (value) => isLandlordView
            ? _landlordChildren(context, ref, value, isBusy)
            : _tenantChildren(context, ref, value),
      ),
    );
  }

  List<Widget> _landlordChildren(
    BuildContext context,
    WidgetRef ref,
    EvictionCommitment? value,
    bool isBusy,
  ) {
    final bool isActive = contract.status == ContractStatus.active;
    switch (value?.status) {
      case null:
      case EvictionStatus.cancelled:
        if (!isActive) {
          return const [_EmptyNote('Tahliye taahhütnamesi alınmadı.')];
        }
        final bool isOpen = isEvictionWindowOpen(contract);
        return [
          _EmptyNote(
            isOpen
                ? 'Kiracının taşınmasının üzerinden $evictionWaitingDays gün '
                      'geçti. Dilerseniz tahliye taahhütnamesi '
                      'gönderebilirsiniz (isteğe bağlı).'
                : evictionTooEarlyMessage(evictionAvailableFrom(contract)),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            key: const Key('detail_eviction_request'),
            onPressed: isOpen && !isBusy
                ? () => _openRequest(context, value)
                : null,
            icon: const Icon(Icons.send_outlined),
            label: const Text('Taahhütname Talep Et'),
          ),
        ];
      case EvictionStatus.requested:
        return [
          _Field('Durum', 'Kiracının yanıtı bekleniyor'),
          _Field('Tahliye tarihi', Formatters.date(value!.evictionDate)),
          _Field('Gönderildi', Formatters.dateTime(value.requestedAt)),
          const SizedBox(height: 8),
          ..._signatureTiles(value),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('detail_eviction_cancel'),
            onPressed: isBusy ? null : () => _cancel(context, ref),
            icon: const Icon(Icons.close),
            label: const Text('Talebi İptal Et'),
          ),
        ];
      case EvictionStatus.objected:
        return [
          ObjectionNote(
            key: const Key('detail_eviction_objection'),
            title: 'Kiracı itiraz etti',
            objection: value!.objection ?? '',
            objectedAt: value.objectedAt,
          ),
          const SizedBox(height: 8),
          _Field('Önerilen tarih', Formatters.date(value.evictionDate)),
          const SizedBox(height: 12),
          if (isActive)
            FilledButton.tonalIcon(
              key: const Key('detail_eviction_resend'),
              onPressed: isBusy ? null : () => _openRequest(context, value),
              icon: const Icon(Icons.edit_calendar_outlined),
              label: const Text('Düzenle ve Yeniden Gönder'),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('detail_eviction_cancel'),
            onPressed: isBusy ? null : () => _cancel(context, ref),
            icon: const Icon(Icons.close),
            label: const Text('Talebi İptal Et'),
          ),
        ];
      case EvictionStatus.signed:
        return _signedChildren(context, ref, value!);
    }
  }

  List<Widget> _tenantChildren(
    BuildContext context,
    WidgetRef ref,
    EvictionCommitment? value,
  ) {
    switch (value?.status) {
      case null:
      case EvictionStatus.cancelled:
        return const [
          _EmptyNote('Ev sahibi tahliye taahhütnamesi talep etmedi.'),
        ];
      case EvictionStatus.requested:
        return [
          const _EmptyNote(
            'Ev sahibiniz tahliye taahhütnamesi talep etti. Belgeyi '
            'inceleyip imzalayabilir veya itiraz edebilirsiniz.',
          ),
          const SizedBox(height: 8),
          _Field('Tahliye tarihi', Formatters.date(value!.evictionDate)),
          const SizedBox(height: 8),
          ..._signatureTiles(value),
          if (contract.status == ContractStatus.active) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('detail_eviction_review'),
              onPressed: () => _openReview(context, value),
              icon: const Icon(Icons.rate_review_outlined),
              label: const Text('İncele ve Yanıtla'),
            ),
          ],
        ];
      case EvictionStatus.objected:
        return [
          ObjectionNote(
            key: const Key('detail_eviction_objection'),
            title: 'İtirazınız ev sahibine iletildi',
            objection: value!.objection ?? '',
            objectedAt: value.objectedAt,
          ),
        ];
      case EvictionStatus.signed:
        return _signedChildren(context, ref, value!);
    }
  }

  /// Taahhütnamenin iki imzası. Sıra: önce ev sahibi (talebi gönderirken),
  /// sonra kiracı.
  List<Widget> _signatureTiles(EvictionCommitment value) {
    return [
      _SignatureTile(
        key: const Key('detail_eviction_signature_landlord'),
        title: '1. Ev Sahibi',
        signUrl: value.landlordSignUrl,
        signedAt: value.landlordSignedAt,
      ),
      const SizedBox(height: 12),
      _SignatureTile(
        key: const Key('detail_eviction_signature'),
        title: '2. Kiracı',
        signUrl: value.tenantSignUrl,
        signedAt: value.commitmentDate,
      ),
    ];
  }

  List<Widget> _signedChildren(
    BuildContext context,
    WidgetRef ref,
    EvictionCommitment value,
  ) {
    return [
      _Field(
        'Taahhüt tarihi',
        Formatters.date(value.commitmentDate ?? value.requestedAt),
      ),
      _Field('Tahliye tarihi', Formatters.date(value.evictionDate)),
      const SizedBox(height: 8),
      ..._signatureTiles(value),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        key: const Key('detail_eviction_pdf'),
        onPressed: () => _openPdf(context, ref, value),
        icon: const Icon(Icons.picture_as_pdf_outlined),
        label: const Text('Taahhütname PDF'),
      ),
    ];
  }
}

/// Sırası gelen kişiyi ve kilit durumunu anlatan bilgi kartı.
class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.contract, required this.isLandlordView});

  final Contract contract;
  final bool isLandlordView;

  (IconData, String) _content() {
    switch (contract.status) {
      case ContractStatus.draft:
        return (Icons.edit_note, 'Bu sözleşme taslak; kiracı henüz göremez.');
      case ContractStatus.pending when !contract.isTenantSigned:
        return isLandlordView
            ? (
                Icons.hourglass_top,
                'Kiracının sözleşmeyi incelemesi ve imzalaması bekleniyor. '
                    'Kiracı imzalayana kadar sözleşmeyi geri çekip '
                    'düzenleyebilirsiniz.',
              )
            : (
                Icons.rate_review_outlined,
                'Sözleşmeyi dikkatlice inceleyin. İmzaladıktan sonra hiçbir '
                    'madde değiştirilemez; ardından ev sahibinin imzası '
                    'beklenir.',
              );
      case ContractStatus.pending:
        return isLandlordView
            ? (
                Icons.how_to_reg_outlined,
                'Kiracı sözleşmeyi imzaladı. İmzanızı eklediğinizde '
                    'sözleşme aktif olur ve kilitlenir.',
              )
            : (
                Icons.hourglass_top,
                'Sözleşmeyi imzaladınız. Ev sahibinin imzası bekleniyor.',
              );
      case ContractStatus.active:
        return (
          Icons.lock_outline,
          'Her iki taraf da imzaladı. Sözleşme aktif ve düzenlemeye kilitli.',
        );
      case ContractStatus.expired:
        return (Icons.event_busy_outlined, 'Bu sözleşmenin süresi doldu.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String text) = _content();
    final Color color = AppColors.adaptive(
      context,
      AppColors.contractStatusColor(contract.status.value),
    );

    return Container(
      key: const Key('detail_status_banner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.secondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Etiket solda, değer sağda; dar ekranda değer alt satıra kayar.
class _Field extends StatelessWidget {
  const _Field(this.label, this.value, {this.selectable = false});

  final String label;
  final String value;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextStyle? valueStyle = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w500,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: selectable
                ? SelectableText(value, style: valueStyle)
                : Text(value, style: valueStyle),
          ),
        ],
      ),
    );
  }
}

class _ListItem extends StatelessWidget {
  const _ListItem({required this.marker, required this.text});

  final String marker;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 24, child: Text(marker)),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

class _SignatureTile extends StatelessWidget {
  const _SignatureTile({
    super.key,
    required this.title,
    required this.signUrl,
    required this.signedAt,
  });

  final String title;
  final String? signUrl;
  final DateTime? signedAt;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String? url = signUrl;
    final DateTime? at = signedAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Dar ekranda durum metni alt satıra kayar; taşma olmaz.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                textAlign: TextAlign.end,
                url == null
                    ? 'İmza bekleniyor'
                    : at == null
                    ? 'İmzalandı'
                    : 'İmzalandı: ${Formatters.dateTime(at)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: url == null
                      ? theme.colorScheme.onSurfaceVariant
                      : AppColors.adaptive(context, AppColors.success),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (url != null)
          SignatureImage(url: url)
        else
          Container(
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Icon(Icons.gesture, color: theme.colorScheme.outlineVariant),
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Alt işlem çubuğu
// -----------------------------------------------------------------------------

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.contract,
    required this.isLandlordView,
    required this.isBusy,
    required this.onSign,
    required this.onWithdraw,
    required this.onObject,
  });

  final Contract contract;
  final bool isLandlordView;
  final bool isBusy;
  final void Function(SignatureSigner signer) onSign;
  final VoidCallback onWithdraw;
  final VoidCallback onObject;

  @override
  Widget build(BuildContext context) {
    final bool isPending = contract.status == ContractStatus.pending;
    final Widget? child;

    if (!isLandlordView && isPending && !contract.isTenantSigned) {
      // Kiracı imzalar veya itiraz eder.
      child = Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('detail_object'),
              onPressed: isBusy ? null : onObject,
              icon: const Icon(Icons.feedback_outlined),
              label: const Text('İtiraz Et'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              key: const Key('detail_sign'),
              onPressed: isBusy ? null : () => onSign(SignatureSigner.tenant),
              icon: const Icon(Icons.draw_outlined),
              label: const Text('İmzala'),
            ),
          ),
        ],
      );
    } else if (isLandlordView &&
        isPending &&
        contract.isTenantSigned &&
        !contract.isLandlordSigned) {
      child = FilledButton.icon(
        key: const Key('detail_sign'),
        onPressed: isBusy ? null : () => onSign(SignatureSigner.landlord),
        icon: const Icon(Icons.verified_outlined),
        label: const Text('İmzala ve Onayla'),
      );
    } else if (isLandlordView && contract.canWithdraw) {
      child = OutlinedButton.icon(
        key: const Key('detail_withdraw'),
        onPressed: isBusy ? null : onWithdraw,
        icon: isBusy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.undo),
        label: const Text('Geri Çek'),
      );
    } else if (contract.status == ContractStatus.active) {
      child = const _LockedNote();
    } else {
      child = null;
    }

    if (child == null) return const SizedBox.shrink();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: child,
      ),
    );
  }
}

class _LockedNote extends StatelessWidget {
  const _LockedNote();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      key: const Key('detail_locked'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.lock_outline, size: 18, color: theme.colorScheme.outline),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Sözleşme imzalandı ve kilitlendi.',
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  const _CenteredMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}
