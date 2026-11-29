import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/mock_data.dart';
import '../../../core/utils/validators.dart';
import '../../auth/domain/app_user.dart';
import '../../auth/providers/active_role_provider.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/contract_repository.dart';
import '../data/firebase_contract_repository.dart';
import '../domain/contract.dart';

// -----------------------------------------------------------------------------
// Depo ve liste
// -----------------------------------------------------------------------------

/// Uygulamanın kullandığı sözleşme deposu (Firestore). Testlerde
/// `MockContractRepository` ile değiştirilir.
final contractRepositoryProvider = Provider<ContractRepository>((ref) {
  return FirebaseContractRepository();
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

/// Hata nesnesini kullanıcıya gösterilecek Türkçe mesaja çevirir.
String contractErrorMessage(Object? error) {
  if (error is ContractException) return error.message;
  return 'Sözleşme kaydedilemedi. Lütfen tekrar deneyin.';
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
  /// Hata olursa [ContractException] fırlatır.
  Future<Contract> save({
    required ContractStatus status,
    required String landlordId,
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
      landlordId: landlordId,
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
      createdAt: editing?.createdAt ?? DateTime.now(),
    );

    state = s.copyWith(isSaving: true);
    final ContractRepository repository = ref.read(contractRepositoryProvider);
    try {
      final Contract saved = editing == null
          ? await repository.createContract(contract)
          : await repository.updateContract(contract);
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
