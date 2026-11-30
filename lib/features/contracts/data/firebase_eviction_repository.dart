import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/services/firebase_error_messages.dart';
import '../../auth/domain/app_user.dart';
import '../domain/contract.dart';
import '../domain/eviction_commitment.dart';
import 'contract_repository.dart';
import 'eviction_repository.dart';

/// `eviction_commitments/{contractId}` belgeleriyle çalışan Firestore deposu.
///
/// Her işlem önce güncel kaydı okuyup kuralları kontrol eder, sonra aynı
/// işlem (transaction) içinde yazar. Aynı kurallar (30 gün sınırı, imza
/// sırası, kim neyi yazabilir) `firestore.rules` içinde de uygulanır.
/// Zaman alanları sunucu saatiyle (`FieldValue.serverTimestamp()`) yazılır.
class FirebaseEvictionRepository implements EvictionRepository {
  FirebaseEvictionRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _doc(String contractId) =>
      _firestore.collection('eviction_commitments').doc(contractId);

  /// Sunucu saati beklenen alanlar. Yazma sunucuya ulaşana kadar yerel
  /// kopyada boş (`null`) görünürler; o kısa sürede "şimdi" kullanılır.
  static const List<String> _serverTimeFields = ['requestedAt', 'createdAt'];

  static EvictionCommitment _fromSnapshot(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final Map<String, dynamic> data = {...snapshot.data()!};
    for (final String field in _serverTimeFields) {
      data[field] ??= DateTime.now();
    }
    return EvictionCommitment.fromMap(data);
  }

  @override
  Stream<EvictionCommitment?> watchCommitment(String contractId) {
    return _doc(contractId)
        .snapshots()
        .map((snapshot) => snapshot.exists ? _fromSnapshot(snapshot) : null)
        .handleError((Object error) {
          throw ContractException(
            error is FirebaseException
                ? FirebaseErrorMessages.firestore(
                    error,
                    fallback: 'Taahhütname yüklenemedi. Lütfen tekrar deneyin.',
                  )
                : 'Taahhütname yüklenemedi. Lütfen tekrar deneyin.',
          );
        });
  }

  @override
  Future<EvictionCommitment> requestCommitment({
    required Contract contract,
    required AppUser landlord,
    required DateTime evictionDate,
    required String landlordSignUrl,
  }) {
    return _guard('Talep gönderilemedi. Lütfen tekrar deneyin.', () async {
      final DocumentReference<Map<String, dynamic>> doc = _doc(contract.id);
      await _firestore.runTransaction((transaction) async {
        final DocumentSnapshot<Map<String, dynamic>> current = await transaction
            .get(doc);
        final EvictionCommitment? existing = current.exists
            ? _fromSnapshot(current)
            : null;
        checkCanRequestEviction(
          contract,
          existing: existing,
          userId: landlord.id,
          evictionDate: evictionDate,
        );
        // İtiraz edilen talep yeniden gönderilirken ilk oluşturulma zamanı
        // korunur; yeni veya iptal edilmiş talepte sıfırdan başlar. Ev
        // sahibinin imzası her gönderimde yenilenir, kiracı alanları boştur.
        final bool isResend = existing?.status == EvictionStatus.objected;
        transaction.set(doc, {
          'contractId': contract.id,
          'status': EvictionStatus.requested.value,
          'evictionDate': dateOnly(evictionDate),
          'requestedAt': FieldValue.serverTimestamp(),
          'landlordSignUrl': landlordSignUrl,
          'landlordSignedAt': FieldValue.serverTimestamp(),
          'commitmentDate': null,
          'tenantSignUrl': null,
          'objection': null,
          'objectedAt': null,
          'createdAt': isResend
              ? current.data()!['createdAt']
              : FieldValue.serverTimestamp(),
        });
      });
      return _get(doc);
    });
  }

  @override
  Future<EvictionCommitment> signCommitment({
    required Contract contract,
    required AppUser tenant,
    required String tenantSignUrl,
  }) {
    return _respond(
      contract: contract,
      tenant: tenant,
      fallback: 'Taahhütname kaydedilemedi. Lütfen tekrar deneyin.',
      changes: {
        'status': EvictionStatus.signed.value,
        'tenantSignUrl': tenantSignUrl,
        // Taahhüt tarihi = kiracının imza günü (sunucu saati).
        'commitmentDate': FieldValue.serverTimestamp(),
      },
    );
  }

  @override
  Future<EvictionCommitment> objectToCommitment({
    required Contract contract,
    required AppUser tenant,
    required String objection,
  }) {
    final String? error = validateObjection(objection);
    if (error != null) return Future.error(ContractException(error));
    return _respond(
      contract: contract,
      tenant: tenant,
      fallback: 'İtiraz gönderilemedi. Lütfen tekrar deneyin.',
      changes: {
        'status': EvictionStatus.objected.value,
        'objection': objection.trim(),
        'objectedAt': FieldValue.serverTimestamp(),
      },
    );
  }

  @override
  Future<EvictionCommitment> cancelRequest({
    required Contract contract,
    required AppUser landlord,
  }) {
    return _guard('Talep iptal edilemedi. Lütfen tekrar deneyin.', () async {
      final DocumentReference<Map<String, dynamic>> doc = _doc(contract.id);
      await _firestore.runTransaction((transaction) async {
        final DocumentSnapshot<Map<String, dynamic>> current = await transaction
            .get(doc);
        checkCanCancelEviction(
          contract,
          existing: current.exists ? _fromSnapshot(current) : null,
          userId: landlord.id,
        );
        transaction.update(doc, {'status': EvictionStatus.cancelled.value});
      });
      return _get(doc);
    });
  }

  /// Kiracının yanıtı (imza veya itiraz): yalnızca bekleyen talebe.
  Future<EvictionCommitment> _respond({
    required Contract contract,
    required AppUser tenant,
    required String fallback,
    required Map<String, Object?> changes,
  }) {
    return _guard(fallback, () async {
      final DocumentReference<Map<String, dynamic>> doc = _doc(contract.id);
      await _firestore.runTransaction((transaction) async {
        final DocumentSnapshot<Map<String, dynamic>> current = await transaction
            .get(doc);
        checkCanRespondToEviction(
          contract,
          existing: current.exists ? _fromSnapshot(current) : null,
          userId: tenant.id,
        );
        transaction.update(doc, changes);
      });
      return _get(doc);
    });
  }

  static Future<EvictionCommitment> _get(
    DocumentReference<Map<String, dynamic>> doc,
  ) async {
    return _fromSnapshot(await doc.get());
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
}
