import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/constants/mock_data.dart';
import '../../../core/services/base64_signature_store.dart';
import '../../../core/services/mock_signature_store.dart';
import '../../../core/services/signature_store.dart';
import '../../../core/utils/validators.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/providers/active_role_provider.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/contract_repository.dart';
import '../data/firebase_contract_repository.dart';
import '../data/mock_contract_repository.dart';
import '../domain/contract.dart';

// -----------------------------------------------------------------------------
// Depo ve liste
// -----------------------------------------------------------------------------

/// Uygulamanın kullandığı sözleşme deposu: varsayılan Firestore,
/// `--dart-define=USE_MOCK=true` ile sahte (mock) depo. Testlerde
/// `MockContractRepository` ile değiştirilir.
final contractRepositoryProvider = Provider<ContractRepository>((ref) {
  if (ref.watch(appUseMockProvider)) {
    final MockContractRepository repository = MockContractRepository();
    ref.onDispose(repository.dispose);
    return repository;
  }
  return FirebaseContractRepository();
});

/// İmza deposu: imzalar base64 `data:` adresi olarak sözleşme belgesine
/// yazılır (ekip kararı, 30.11.2026). Demo modunda yükleme gecikmesini
/// taklit eden sahte depo kullanılır.
final signatureStoreProvider = Provider<SignatureStore>((ref) {
  if (ref.watch(appUseMockProvider)) return MockSignatureStore();
  return const Base64SignatureStore();
});

/// Ana ekranda açık olan role göre sözleşme listesi:
/// ev sahibi görünümü → kendi sözleşmeleri, kiracı görünümü → e-postasına
/// gönderilenler. İki rolü olan kullanıcı görünümü değiştirdiğinde liste de
/// değişir.
final userContractsProvider = StreamProvider<List<Contract>>((ref) {
  final AppUser? user = ref.watch(
    authStateChangesProvider.select((auth) => auth.value),
  );
  final UserRole? activeRole = ref.watch(activeRoleProvider);
  if (user == null || activeRole == null) {
    return Stream.value(const <Contract>[]);
  }

  final ContractRepository repository = ref.watch(contractRepositoryProvider);
  return switch (activeRole) {
    UserRole.landlord => repository.watchLandlordContracts(user.id),
    UserRole.tenant => repository.watchTenantContracts(user.email),
  };
});

/// Detay ekranı için tek sözleşme: açık olan role göre listeden seçilir,
/// böylece imza/geri çekme sonrası ekran kendiliğinden güncellenir.
/// Sözleşme bu görünümde yoksa `null`.
final contractByIdProvider = Provider.autoDispose
    .family<AsyncValue<Contract?>, String>((ref, contractId) {
      return ref
          .watch(userContractsProvider)
          .whenData(
            (contracts) =>
                contracts.where((c) => c.id == contractId).firstOrNull,
          );
    });

/// Hata nesnesini kullanıcıya gösterilecek Türkçe mesaja çevirir.
String contractErrorMessage(
  Object? error, {
  String fallback = 'Sözleşme kaydedilemedi. Lütfen tekrar deneyin.',
}) {
  if (error is ContractException) return error.message;
  if (error is SignatureStoreException) return error.message;
  return fallback;
}

// -----------------------------------------------------------------------------
// İmza ve geri çekme
// -----------------------------------------------------------------------------

/// İmzalama / geri çekme işleminin yükleniyor durumu. Hatalar çağırana
/// fırlatılır; ekran Türkçe SnackBar gösterir.
final contractActionsProvider =
    AsyncNotifierProvider.autoDispose<ContractActionsController, void>(
      ContractActionsController.new,
    );

class ContractActionsController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  AppUser _currentUser() {
    final AppUser? user = ref.read(authStateChangesProvider).value;
    if (user == null) {
      throw const ContractException(
        'Oturum bulunamadı. Lütfen tekrar giriş yapın.',
      );
    }
    return user;
  }

  /// İmzayı [SignatureStore]'a kaydeder, sonra sözleşmeye işler. Kurallar
  /// imza yüklenmeden önce de kontrol edilir; böylece geçersiz bir işlemde
  /// boşuna dosya yüklenmez.
  Future<Contract> sign({
    required Contract contract,
    required SignatureSigner signer,
    required Uint8List pngBytes,
  }) {
    return _run(() async {
      final AppUser user = _currentUser();
      switch (signer) {
        case SignatureSigner.tenant:
          checkCanTenantSign(contract, userId: user.id, userEmail: user.email);
        case SignatureSigner.landlord:
          checkCanLandlordSign(contract, userId: user.id);
      }

      final String signUrl = await ref
          .read(signatureStoreProvider)
          .saveSignature(
            contractId: contract.id,
            signer: signer,
            pngBytes: pngBytes,
          );
      final ContractRepository repository = ref.read(
        contractRepositoryProvider,
      );
      return switch (signer) {
        SignatureSigner.tenant => repository.signAsTenant(
          contractId: contract.id,
          tenant: user,
          signUrl: signUrl,
        ),
        SignatureSigner.landlord => repository.signAsLandlord(
          contractId: contract.id,
          landlordId: user.id,
          signUrl: signUrl,
        ),
      };
    });
  }

  /// "Geri çek": kiracı imzalamadıysa sözleşmeyi taslağa döndürür.
  Future<Contract> withdrawToDraft(Contract contract) {
    return _run(() {
      final AppUser user = _currentUser();
      return ref
          .read(contractRepositoryProvider)
          .withdrawToDraft(contractId: contract.id, landlordId: user.id);
    });
  }

  /// Kiracı itirazı: sözleşme taslağa döner, not ev sahibine iletilir.
  Future<Contract> objectToContract(Contract contract, String objection) {
    return _run(() {
      final AppUser user = _currentUser();
      return ref
          .read(contractRepositoryProvider)
          .objectToContract(
            contractId: contract.id,
            tenant: user,
            objection: objection,
          );
    });
  }

  Future<Contract> _run(Future<Contract> Function() action) async {
    state = const AsyncLoading();
    try {
      final Contract result = await action();
      if (ref.mounted) state = const AsyncData(null);
      return result;
    } catch (error, stackTrace) {
      if (ref.mounted) state = AsyncError(error, stackTrace);
      rethrow;
    }
  }
}

// -----------------------------------------------------------------------------
// Sihirbaz
// -----------------------------------------------------------------------------

/// Sihirbazdaki adım sayısı ve başlıkları.
const List<String> contractWizardStepTitles = [
  'Mülk Bilgileri',
  'Kiracı Bilgileri',
  'Ödeme Bilgileri',
  'Sözleşme Tarihleri',
  'Demirbaş Listesi',
  'Özel Şartlar',
  'Özet ve Kaydet',
];

/// Sihirbaz durumu. Parametre: düzenlenecek taslak (yeni sözleşmede `null`).
/// Sihirbaz kapanınca durum bellekten silinir (`autoDispose`).
final contractWizardProvider = NotifierProvider.autoDispose
    .family<ContractWizardController, ContractWizardState, Contract?>(
      ContractWizardController.new,
    );

const Object _unset = Object();

/// Sihirbazda girilen verilerin tamamı. Alanlar adımlar arasında korunur.
class ContractWizardState {
  const ContractWizardState({
    this.currentStep = 0,
    this.editingContract,
    this.propertyAddress = '',
    this.propertyType,
    this.daskPolicyNo = '',
    this.tenantEmail = '',
    this.monthlyRent,
    this.depositAmount,
    this.landlordIban = '',
    this.paymentMethod = PaymentMethod.bankTransfer,
    this.paymentDay,
    this.startDate,
    this.endDate,
    this.inventoryList = const [],
    this.selectedTerms = const [],
    this.customTermsText = '',
    this.hasChanges = false,
    this.isSaving = false,
  });

  /// Taslağı düzenlemek için var olan sözleşmeden doldurur. Hazır listede
  /// olmayan özel şartlar serbest metne (her satıra bir madde) aktarılır.
  factory ContractWizardState.fromContract(Contract contract) {
    final List<String> predefined = MockData.predefinedSpecialTerms;
    return ContractWizardState(
      editingContract: contract,
      propertyAddress: contract.propertyAddress,
      propertyType: contract.propertyType,
      daskPolicyNo: contract.daskPolicyNo ?? '',
      tenantEmail: contract.tenantEmail,
      monthlyRent: contract.monthlyRent,
      depositAmount: contract.depositAmount,
      landlordIban: contract.landlordIban,
      paymentMethod: contract.paymentMethod,
      paymentDay: contract.paymentDay,
      startDate: contract.startDate,
      endDate: contract.endDate,
      inventoryList: contract.inventoryList,
      selectedTerms: contract.specialTerms.where(predefined.contains).toList(),
      customTermsText: contract.specialTerms
          .where((term) => !predefined.contains(term))
          .join('\n'),
    );
  }

  final int currentStep;
  final Contract? editingContract;
  final String propertyAddress;
  final PropertyType? propertyType;
  final String daskPolicyNo;
  final String tenantEmail;
  final double? monthlyRent;
  final double? depositAmount;
  final String landlordIban;
  final PaymentMethod paymentMethod;
  final int? paymentDay;
  final DateTime? startDate;
  final DateTime? endDate;
  final List<String> inventoryList;
  final List<String> selectedTerms;
  final String customTermsText;

  /// Kaydedilmemiş değişiklik var mı (çıkışta onay sormak için).
  final bool hasChanges;
  final bool isSaving;

  bool get isEditing => editingContract != null;
  bool get isLastStep => currentStep == contractWizardStepTitles.length - 1;

  /// Aylık kiradan otomatik hesaplanan yıllık kira.
  double? get yearlyRent => monthlyRent == null ? null : monthlyRent! * 12;

  /// Kaydedilecek özel şartlar: seçilen hazır şartlar (listedeki sırayla) +
  /// serbest metindeki her dolu satır.
  List<String> get specialTerms => [
    ...MockData.predefinedSpecialTerms.where(selectedTerms.contains),
    ...customTermsText
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty),
  ];

  ContractWizardState copyWith({
    int? currentStep,
    String? propertyAddress,
    Object? propertyType = _unset,
    String? daskPolicyNo,
    String? tenantEmail,
    Object? monthlyRent = _unset,
    Object? depositAmount = _unset,
    String? landlordIban,
    PaymentMethod? paymentMethod,
    Object? paymentDay = _unset,
    Object? startDate = _unset,
    Object? endDate = _unset,
    List<String>? inventoryList,
    List<String>? selectedTerms,
    String? customTermsText,
    bool? hasChanges,
    bool? isSaving,
  }) {
    return ContractWizardState(
      currentStep: currentStep ?? this.currentStep,
      editingContract: editingContract,
      propertyAddress: propertyAddress ?? this.propertyAddress,
      propertyType: identical(propertyType, _unset)
          ? this.propertyType
          : propertyType as PropertyType?,
      daskPolicyNo: daskPolicyNo ?? this.daskPolicyNo,
      tenantEmail: tenantEmail ?? this.tenantEmail,
      monthlyRent: identical(monthlyRent, _unset)
          ? this.monthlyRent
          : monthlyRent as double?,
      depositAmount: identical(depositAmount, _unset)
          ? this.depositAmount
          : depositAmount as double?,
      landlordIban: landlordIban ?? this.landlordIban,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentDay: identical(paymentDay, _unset)
          ? this.paymentDay
          : paymentDay as int?,
      startDate: identical(startDate, _unset)
          ? this.startDate
          : startDate as DateTime?,
      endDate: identical(endDate, _unset) ? this.endDate : endDate as DateTime?,
      inventoryList: inventoryList ?? this.inventoryList,
      selectedTerms: selectedTerms ?? this.selectedTerms,
      customTermsText: customTermsText ?? this.customTermsText,
      hasChanges: hasChanges ?? this.hasChanges,
      isSaving: isSaving ?? this.isSaving,
    );
  }
}

class ContractWizardController extends Notifier<ContractWizardState> {
  ContractWizardController(this.initialContract);

  final Contract? initialContract;

  @override
  ContractWizardState build() {
    final Contract? contract = initialContract;
    return contract == null
        ? const ContractWizardState()
        : ContractWizardState.fromContract(contract);
  }

  /// Form alanı değişikliklerini uygular ve "kaydedilmemiş değişiklik var"
  /// olarak işaretler.
  void edit(ContractWizardState Function(ContractWizardState s) change) {
    state = change(state).copyWith(hasChanges: true);
  }

  void goToStep(int step) {
    if (step < 0 || step >= contractWizardStepTitles.length) return;
    state = state.copyWith(currentStep: step);
  }

  void nextStep() => goToStep(state.currentStep + 1);

  void previousStep() => goToStep(state.currentStep - 1);

  /// Başlangıç tarihini ayarlar; bitiş boşsa veya artık geçersizse
  /// varsayılan olarak 1 yıl sonrasını önerir.
  void setStartDate(DateTime date) {
    final DateTime start = DateTime(date.year, date.month, date.day);
    final DateTime? end = state.endDate;
    edit(
      (s) => s.copyWith(
        startDate: start,
        endDate: end == null || !end.isAfter(start)
            ? DateTime(start.year + 1, start.month, start.day)
            : end,
      ),
    );
  }

  void setEndDate(DateTime date) {
    edit((s) => s.copyWith(endDate: DateTime(date.year, date.month, date.day)));
  }

  void toggleInventoryItem(String item) {
    final List<String> items = [...state.inventoryList];
    items.contains(item) ? items.remove(item) : items.add(item);
    edit((s) => s.copyWith(inventoryList: items));
  }

  /// Listeye yeni demirbaş ekler. Boşsa veya zaten varsa `false` döner.
  bool addInventoryItem(String item) {
    final String trimmed = item.trim();
    if (trimmed.isEmpty) return false;
    final bool exists = state.inventoryList.any(
      (e) => e.toLowerCase() == trimmed.toLowerCase(),
    );
    if (exists) return false;
    edit((s) => s.copyWith(inventoryList: [...s.inventoryList, trimmed]));
    return true;
  }

  void toggleTerm(String term) {
    final List<String> terms = [...state.selectedTerms];
    terms.contains(term) ? terms.remove(term) : terms.add(term);
    edit((s) => s.copyWith(selectedTerms: terms));
  }

  /// Sözleşmeyi verilen durumla kaydeder: yeni sözleşmede
  /// `createContract`, taslak düzenlemede `updateContract` kullanılır.
  /// Ev sahibinin ad/TC/telefonu her kayıtta [landlord] profilinden
  /// kopyalanır. Hata olursa [ContractException] fırlatır.
  Future<Contract> save({
    required ContractStatus status,
    required AppUser landlord,
  }) async {
    final ContractWizardState s = state;
    if (s.propertyType == null ||
        s.monthlyRent == null ||
        s.depositAmount == null ||
        s.paymentDay == null ||
        s.startDate == null ||
        s.endDate == null) {
      throw const ContractException('Lütfen tüm zorunlu alanları doldurun.');
    }

    final Contract? editing = s.editingContract;
    final String dask = s.daskPolicyNo.trim();
    final Contract contract = Contract(
      id: editing?.id ?? '',
      landlordId: landlord.id,
      tenantId: editing?.tenantId,
      tenantEmail: s.tenantEmail,
      propertyAddress: s.propertyAddress.trim(),
      propertyType: s.propertyType!,
      daskPolicyNo: dask.isEmpty ? null : dask,
      monthlyRent: s.monthlyRent!,
      depositAmount: s.depositAmount!,
      landlordIban: Validators.normalizeIban(s.landlordIban),
      paymentMethod: s.paymentMethod,
      paymentDay: s.paymentDay!,
      startDate: s.startDate!,
      endDate: s.endDate!,
      inventoryList: s.inventoryList,
      specialTerms: s.specialTerms,
      status: status,
      landlordSignUrl: editing?.landlordSignUrl,
      tenantSignUrl: editing?.tenantSignUrl,
      // Kiracının itiraz notu taslakta görünmeye devam eder; sözleşme
      // yeniden kiracıya gönderilince temizlenir.
      tenantObjection: status == ContractStatus.draft
          ? editing?.tenantObjection
          : null,
      objectedAt: status == ContractStatus.draft ? editing?.objectedAt : null,
      createdAt: editing?.createdAt ?? DateTime.now(),
    );

    state = s.copyWith(isSaving: true);
    final ContractRepository repository = ref.read(contractRepositoryProvider);
    try {
      final Contract saved = editing == null
          ? await repository.createContract(contract, landlord: landlord)
          : await repository.updateContract(contract, landlord: landlord);
      if (ref.mounted) {
        state = state.copyWith(isSaving: false, hasChanges: false);
      }
      return saved;
    } catch (_) {
      if (ref.mounted) state = state.copyWith(isSaving: false);
      rethrow;
    }
  }
}
