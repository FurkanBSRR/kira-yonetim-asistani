import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/services/firebase_error_messages.dart';
import '../../auth/domain/app_user.dart';
import '../domain/contract.dart';
import 'contract_repository.dart';

/// `contracts` koleksiyonuyla çalışan Cloud Firestore sözleşme deposu.
///
/// Her işlem önce güncel belgeyi okuyup kuralları (`checkCan…`) kontrol eder,
/// sonra aynı işlem (transaction) içinde yazar; böylece arada başka bir
/// değişiklik olduysa kural atlanmaz. Aynı kurallar `firestore.rules` içinde
/// de uygulanır; buradaki kontroller kullanıcıya anlaşılır Türkçe mesaj
/// gösterilmesi içindir.
///
/// İmza ve itiraz zamanları istemci saatiyle değil, sunucuda
/// `FieldValue.serverTimestamp()` ile yazılır (kurallar `== request.time`
/// ister).
///
/// Listeler istemci tarafında `createdAt`'e göre sıralanır; böylece
/// Firestore'da ek bileşik dizin (composite index) tanımlamak gerekmez.
class FirebaseContractRepository implements ContractRepository {
  FirebaseContractRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _contracts =>
      _firestore.collection('contracts');

  /// Kiracının görebileceği durumlar (taslaklar hariç). Güvenlik kuralları
  /// da aynı listeyi kontrol eder; sorgu bu filtreyi içermezse reddedilir.
  static final List<String> tenantVisibleStatuses = [
    ContractStatus.pending.value,
    ContractStatus.active.value,
    ContractStatus.expired.value,
  ];

  @override
  Stream<List<Contract>> watchLandlordContracts(String landlordId) {
    return _watch(_contracts.where('landlordId', isEqualTo: landlordId));
  }

  @override
  Stream<List<Contract>> watchTenantContracts(String tenantEmail) {
    return _watch(
      _contracts
          .where('tenantEmail', isEqualTo: Contract.normalizeEmail(tenantEmail))
          .where('status', whereIn: tenantVisibleStatuses),
    );
  }

  @override
  Future<Contract> createContract(
    Contract contract, {
    required AppUser landlord,
  }) {
    return _guard('Sözleşme kaydedilemedi. Lütfen tekrar deneyin.', () async {
      checkContractBusinessRules(contract);
      final DocumentReference<Map<String, dynamic>> doc = _contracts.doc();
      // Ev sahibinin ad/TC/telefonu güncel profilden kopyalanır; kurallar
      // bunların yazanın kendi `users` belgesiyle aynı olduğunu doğrular.
      final Contract saved = withLandlordProfile(
        contract,
        landlord,
      ).copyWith(id: doc.id, clearObjection: true);
      await doc.set(_landlordWriteMap(saved));
      return saved;
    });
  }

  @override
  Future<Contract> updateContract(
    Contract contract, {
    required AppUser landlord,
  }) {
    return _guard('Sözleşme güncellenemedi. Lütfen tekrar deneyin.', () async {
      checkContractBusinessRules(contract);
      final Contract withProfile = withLandlordProfile(contract, landlord);
      final DocumentReference<Map<String, dynamic>> doc = _contracts.doc(
        contract.id,
      );
      await _firestore.runTransaction((transaction) async {
        final Map<String, dynamic> current = await _read(transaction, doc);
        checkContractEditable(
          ContractStatus.fromValue(current['status'] as String),
        );
        final Map<String, dynamic> data = _landlordWriteMap(withProfile);
        // Kiracının itiraz notu taslakta aynen korunur (ev sahibi notu
        // değiştiremez); sözleşme yeniden gönderilince temizlenir.
        if (withProfile.status == ContractStatus.draft) {
          data['tenantObjection'] = current['tenantObjection'];
          data['objectedAt'] = current['objectedAt'];
        }
        transaction.set(doc, data);
      });
      return withProfile.status == ContractStatus.draft
          ? withProfile
          : withProfile.copyWith(clearObjection: true);
    });
  }

  @override
  Future<Contract> signAsTenant({
    required String contractId,
    required AppUser tenant,
    required String signUrl,
  }) {
    return _guard('İmza kaydedilemedi. Lütfen tekrar deneyin.', () async {
      final DocumentReference<Map<String, dynamic>> doc = _contracts.doc(
        contractId,
      );
      await _firestore.runTransaction((transaction) async {
        final Contract current = Contract.fromMap(
          contractId,
          await _read(transaction, doc),
        );
        checkCanTenantSign(current, userId: tenant.id, userEmail: tenant.email);
        // Yalnızca imza alanları yazılır; maddeler kilitlidir.
        transaction.update(doc, {
          'tenantSignUrl': signUrl,
          'tenantId': tenant.id,
          'tenantSignedAt': FieldValue.serverTimestamp(),
          'tenantName': tenant.fullName,
          'tenantTcNo': tenant.tcNo,
          'tenantPhone': tenant.phone,
        });
      });
      return _get(doc);
    });
  }

  @override
  Future<Contract> signAsLandlord({
    required String contractId,
    required String landlordId,
    required String signUrl,
  }) {
    return _guard('İmza kaydedilemedi. Lütfen tekrar deneyin.', () async {
      final DocumentReference<Map<String, dynamic>> doc = _contracts.doc(
        contractId,
      );
      await _firestore.runTransaction((transaction) async {
        final Contract current = Contract.fromMap(
          contractId,
          await _read(transaction, doc),
        );
        checkCanLandlordSign(current, userId: landlordId);
        transaction.update(doc, {
          'landlordSignUrl': signUrl,
          'landlordSignedAt': FieldValue.serverTimestamp(),
          'status': ContractStatus.active.value,
        });
      });
      return _get(doc);
    });
  }

  @override
  Future<Contract> withdrawToDraft({
    required String contractId,
    required String landlordId,
  }) {
    return _guard('Sözleşme geri çekilemedi. Lütfen tekrar deneyin.', () async {
      final DocumentReference<Map<String, dynamic>> doc = _contracts.doc(
        contractId,
      );
      await _firestore.runTransaction((transaction) async {
        final Contract current = Contract.fromMap(
          contractId,
          await _read(transaction, doc),
        );
        checkCanWithdraw(current, userId: landlordId);
        transaction.update(doc, {'status': ContractStatus.draft.value});
      });
      return _get(doc);
    });
  }

  @override
  Future<Contract> markExpired({
    required String contractId,
    required String userId,
  }) {
    return _guard(
      'Sözleşme durumu güncellenemedi. Lütfen tekrar deneyin.',
      () async {
        final DocumentReference<Map<String, dynamic>> doc = _contracts.doc(
          contractId,
        );
        await _firestore.runTransaction((transaction) async {
          final Contract current = Contract.fromMap(
            contractId,
            await _read(transaction, doc),
          );
          checkCanExpire(current, userId: userId);
          // Yalnızca durum değişir; kurallar bitiş tarihini sunucu saatiyle
          // karşılaştırır.
          transaction.update(doc, {'status': ContractStatus.expired.value});
        });
        return _get(doc);
      },
    );
  }

  @override
  Future<Contract> objectToContract({
    required String contractId,
    required AppUser tenant,
    required String objection,
  }) {
    return _guard('İtiraz gönderilemedi. Lütfen tekrar deneyin.', () async {
      final DocumentReference<Map<String, dynamic>> doc = _contracts.doc(
        contractId,
      );
      late Contract current;
      await _firestore.runTransaction((transaction) async {
        current = Contract.fromMap(contractId, await _read(transaction, doc));
        checkCanObjectToContract(
          current,
          userId: tenant.id,
          userEmail: tenant.email,
          objection: objection,
        );
        transaction.update(doc, {
          'status': ContractStatus.draft.value,
          'tenantObjection': objection.trim(),
          'objectedAt': FieldValue.serverTimestamp(),
        });
      });
      // Taslak kiracıya kapalı olduğu için yeniden okunamaz; sonucu
      // yerelde oluşturuyoruz.
      return current.copyWith(
        status: ContractStatus.draft,
        tenantObjection: objection.trim(),
        objectedAt: DateTime.now(),
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Yardımcılar
  // ---------------------------------------------------------------------------

  /// Ev sahibinin yazdığı alanlar: şemadaki tüm maddeler + ev sahibi
  /// bilgileri. İmza, kiracı bilgisi ve itiraz alanları boş yazılır
  /// (taslakta itiraz notu [updateContract] içinde korunur).
  static Map<String, dynamic> _landlordWriteMap(Contract contract) {
    return {
      ...contract.toMap(),
      'tenantSignedAt': null,
      'landlordSignedAt': null,
      'landlordName': contract.landlordName,
      'landlordTcNo': contract.landlordTcNo,
      'landlordPhone': contract.landlordPhone,
      'tenantName': null,
      'tenantTcNo': null,
      'tenantPhone': null,
      'tenantObjection': null,
      'objectedAt': null,
    };
  }

  static Future<Map<String, dynamic>> _read(
    Transaction transaction,
    DocumentReference<Map<String, dynamic>> doc,
  ) async {
    final DocumentSnapshot<Map<String, dynamic>> snapshot = await transaction
        .get(doc);
    if (!snapshot.exists) {
      throw const ContractException('Sözleşme bulunamadı.');
    }
    return snapshot.data()!;
  }

  /// Yazmadan sonra güncel belgeyi (sunucu saatleri dolmuş haliyle) okur.
  static Future<Contract> _get(
    DocumentReference<Map<String, dynamic>> doc,
  ) async {
    final DocumentSnapshot<Map<String, dynamic>> snapshot = await doc.get();
    return Contract.fromMap(doc.id, snapshot.data()!);
  }

  /// Firebase hatalarını Türkçe [ContractException]'a çevirir.
  static Future<T> _guard<T>(
    String fallback,
    Future<T> Function() action,
  ) async {
    try {
      return await action();
    } on ContractException {
      rethrow;
    } on FirebaseException catch (e) {
      throw ContractException(
        FirebaseErrorMessages.firestore(e, fallback: fallback),
      );
    }
  }

  /// Sorgu sonucunu canlı dinler; hataları Türkçe [ContractException]'a
  /// çevirir.
  Stream<List<Contract>> _watch(Query<Map<String, dynamic>> query) {
    return query
        .snapshots()
        .map((snapshot) {
          final List<Contract> contracts =
              snapshot.docs
                  .map((doc) => Contract.fromMap(doc.id, doc.data()))
                  .toList()
                ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return List<Contract>.unmodifiable(contracts);
        })
        .transform(
          StreamTransformer<List<Contract>, List<Contract>>.fromHandlers(
            handleError: (error, stackTrace, sink) {
              sink.addError(
                ContractException(
                  error is FirebaseException
                      ? FirebaseErrorMessages.firestore(
                          error,
                          fallback:
                              'Sözleşmeler yüklenemedi. Lütfen tekrar deneyin.',
                        )
                      : 'Sözleşmeler yüklenemedi. Lütfen tekrar deneyin.',
                ),
                stackTrace,
              );
            },
          ),
        );
  }
}
