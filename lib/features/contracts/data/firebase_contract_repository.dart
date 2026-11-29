import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/services/firebase_error_messages.dart';
import '../domain/contract.dart';
import 'contract_repository.dart';

/// `contracts` koleksiyonuyla çalışan Cloud Firestore sözleşme deposu.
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
  Future<Contract> createContract(Contract contract) async {
    checkContractBusinessRules(contract);
    try {
      final DocumentReference<Map<String, dynamic>> doc = _contracts.doc();
      final Contract saved = contract.copyWith(id: doc.id);
      await doc.set(saved.toMap());
      return saved;
    } on FirebaseException catch (e) {
      throw ContractException(
        FirebaseErrorMessages.firestore(
          e,
          fallback: 'Sözleşme kaydedilemedi. Lütfen tekrar deneyin.',
        ),
      );
    }
  }

  @override
  Future<Contract> updateContract(Contract contract) async {
    checkContractBusinessRules(contract);
    try {
      final DocumentReference<Map<String, dynamic>> doc = _contracts.doc(
        contract.id,
      );
      // Okuma ve yazma tek işlemde: arada sözleşme aktif olduysa kilit
      // atlanmasın.
      await _firestore.runTransaction((transaction) async {
        final DocumentSnapshot<Map<String, dynamic>> current = await transaction
            .get(doc);
        if (!current.exists) {
          throw const ContractException('Güncellenecek sözleşme bulunamadı.');
        }
        final ContractStatus status = ContractStatus.fromValue(
          current.data()!['status'] as String,
        );
        if (status == ContractStatus.active ||
            status == ContractStatus.expired) {
          throw const ContractException(
            'Bu sözleşme kilitli olduğu için düzenlenemez.',
          );
        }
        transaction.set(doc, contract.toMap());
      });
      return contract;
    } on ContractException {
      rethrow;
    } on FirebaseException catch (e) {
      throw ContractException(
        FirebaseErrorMessages.firestore(
          e,
          fallback: 'Sözleşme güncellenemedi. Lütfen tekrar deneyin.',
        ),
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
