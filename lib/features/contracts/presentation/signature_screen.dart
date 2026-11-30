import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/signature_store.dart';
import '../domain/contract.dart';
import '../providers/contract_providers.dart';
import 'signature_pad_screen.dart';

/// Sözleşme imza ekranı. Başarılı olursa güncel [Contract] ile kapanır.
///
/// Çizim ve PNG dönüştürme [SignaturePadScreen]'dedir; bu ekran yalnızca
/// metinleri ve imzanın sözleşmeye işlenmesini belirler.
class SignatureScreen extends ConsumerWidget {
  const SignatureScreen({
    super.key,
    required this.contract,
    required this.signer,
  });

  final Contract contract;
  final SignatureSigner signer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isTenant = signer == SignatureSigner.tenant;
    // autoDispose işlem provider'ı kayıt sürerken kapanmasın diye dinlenir.
    ref.watch(contractActionsProvider);

    return SignaturePadScreen<Contract>(
      title: 'Sözleşmeyi İmzala',
      headline: contract.propertyAddress,
      description: isTenant
          ? 'Aşağıdaki alana parmağınızla imzanızı atın. İmzaladıktan sonra '
                'sözleşmenin hiçbir maddesi değiştirilemez.'
          : 'Aşağıdaki alana parmağınızla imzanızı atın. İmzanızla birlikte '
                'sözleşme aktif olur ve kilitlenir.',
      acceptLabel: isTenant
          ? 'Sözleşmenin tüm maddelerini okudum ve kabul ediyorum.'
          : 'Sözleşmeyi onaylıyorum; aktif olup kilitleneceğini biliyorum.',
      errorFallback: 'İmza kaydedilemedi. Lütfen tekrar deneyin.',
      onSave: (pngBytes) => ref
          .read(contractActionsProvider.notifier)
          .sign(contract: contract, signer: signer, pngBytes: pngBytes),
    );
  }
}
