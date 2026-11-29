import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/services/firebase_error_messages.dart';
import '../domain/app_user.dart';
import 'auth_repository.dart';

/// Firebase Authentication + Cloud Firestore ile çalışan kimlik doğrulama
/// deposu.
///
/// Kayıt sırası (yarım hesap kalmaması için):
/// 1. Firebase Auth hesabı oluşturulur.
/// 2. `users/{uid}` profili ve `tcIndex/{tcNo}` kaydı TEK bir toplu yazmayla
///    (batch) birlikte kaydedilir. Güvenlik kuralları `tcIndex` belgesinin
///    üzerine yazılmasına izin vermediği için aynı TC ile ikinci kayıt
///    reddedilir.
/// 3. 2. adım başarısız olursa Auth hesabı silinir.
///
/// Uygulama 1. ve 2. adım arasında kapanırsa profilsiz bir Auth hesabı
/// kalabilir; bu hesapla giriş denendiğinde hesap silinir ve kullanıcıdan
/// yeniden kayıt olması istenir.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance {
    _subscription = _auth
        .authStateChanges()
        // Kayıt sürerken profil henüz yazılmamıştır; bu ara olayları atla.
        // Kayıt bitince kullanıcı [register] içinde elle yayınlanır.
        .where((_) => !_isRegistering)
        .asyncMap(_loadProfile)
        .listen(_emit);
  }

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  late final StreamSubscription<AppUser?> _subscription;
  final StreamController<AppUser?> _stateController =
      StreamController<AppUser?>.broadcast();

  AppUser? _currentUser;

  /// Firebase'den ilk oturum bilgisi geldi mi? Gelmeden önce dinleyiciye
  /// `null` gönderilmez; aksi halde oturumu açık kullanıcı açılışta bir anlık
  /// giriş ekranını görürdü.
  bool _isInitialized = false;
  bool _isRegistering = false;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  CollectionReference<Map<String, dynamic>> get _tcIndex =>
      _firestore.collection('tcIndex');

  @override
  AppUser? get currentUser => _currentUser;

  @override
  Stream<AppUser?> authStateChanges() {
    late final StreamController<AppUser?> controller;
    StreamSubscription<AppUser?>? subscription;

    controller = StreamController<AppUser?>(
      onListen: () {
        if (_isInitialized) controller.add(_currentUser);
        subscription = _stateController.stream.listen(
          controller.add,
          onDone: controller.close,
        );
      },
      onCancel: () => subscription?.cancel(),
    );

    return controller.stream;
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final User user = credential.user!;
      final DocumentSnapshot<Map<String, dynamic>> doc = await _users
          .doc(user.uid)
          .get();

      if (!doc.exists) {
        // Kaydı yarıda kalmış hesap: temizle ki aynı e-postayla yeniden
        // kayıt olunabilsin.
        await _deleteAuthUserQuietly(user);
        throw const AuthException(
          'Hesap kaydınız tamamlanmamış. Lütfen yeniden kayıt olun.',
        );
      }

      final AppUser appUser = AppUser.fromMap(doc.id, doc.data()!);
      _emit(appUser);
      return appUser;
    } on AuthException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthException(FirebaseErrorMessages.auth(e));
    } on FirebaseException catch (e) {
      await _auth.signOut();
      throw AuthException(
        FirebaseErrorMessages.firestore(
          e,
          fallback: 'Hesap bilgileri alınamadı. Lütfen tekrar deneyin.',
        ),
      );
    } catch (_) {
      throw const AuthException('Giriş yapılamadı. Lütfen tekrar deneyin.');
    }
  }

  @override
  Future<AppUser> register({
    required String fullName,
    required String email,
    required String password,
    required String tcNo,
    required String phone,
  }) async {
    _isRegistering = true;
    User? createdUser;
    try {
      final UserCredential credential = await _auth
          .createUserWithEmailAndPassword(
            email: email.trim().toLowerCase(),
            password: password,
          );
      createdUser = credential.user!;

      final AppUser appUser = AppUser(
        id: createdUser.uid,
        fullName: fullName.trim(),
        email: createdUser.email ?? email.trim().toLowerCase(),
        tcNo: tcNo,
        phone: phone,
        createdAt: DateTime.now(),
      );

      final WriteBatch batch = _firestore.batch()
        ..set(_users.doc(appUser.id), appUser.toMap())
        ..set(_tcIndex.doc(tcNo), {'uid': appUser.id});
      await batch.commit();

      _isRegistering = false;
      _emit(appUser);
      return appUser;
    } on FirebaseAuthException catch (e) {
      // Auth hesabı hiç oluşmadı; geri alınacak bir şey yok.
      throw AuthException(FirebaseErrorMessages.auth(e));
    } on FirebaseException catch (e) {
      await _deleteAuthUserQuietly(createdUser);
      // Kurallar `tcIndex/{tcNo}` belgesi zaten varsa yazmayı reddeder.
      if (e.code == 'permission-denied') {
        throw const AuthException(
          'Bu TC kimlik numarasıyla kayıtlı bir hesap zaten var.',
        );
      }
      throw AuthException(
        FirebaseErrorMessages.firestore(
          e,
          fallback: 'Kayıt tamamlanamadı. Lütfen tekrar deneyin.',
        ),
      );
    } catch (_) {
      await _deleteAuthUserQuietly(createdUser);
      throw const AuthException('Kayıt tamamlanamadı. Lütfen tekrar deneyin.');
    } finally {
      _isRegistering = false;
    }
  }

  @override
  Future<AppUser> addRoles(Set<UserRole> roles) async {
    final AppUser? current = _currentUser;
    if (current == null) {
      throw const AuthException(
        'Oturumunuz kapalı. Lütfen tekrar giriş yapın.',
      );
    }
    if (roles.isEmpty) {
      throw const AuthException('Lütfen en az bir rol seçin.');
    }

    try {
      // arrayUnion: var olan roller korunur, aynı rol iki kez eklenmez.
      await _users.doc(current.id).update({
        'roles': FieldValue.arrayUnion(
          roles.map((role) => role.value).toList(),
        ),
      });
      final AppUser updated = current.copyWith(
        roles: {...current.roles, ...roles},
      );
      _emit(updated);
      return updated;
    } on FirebaseException catch (e) {
      throw AuthException(
        FirebaseErrorMessages.firestore(
          e,
          fallback: 'Rol kaydedilemedi. Lütfen tekrar deneyin.',
        ),
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } on FirebaseAuthException catch (e) {
      throw AuthException(
        FirebaseErrorMessages.auth(
          e,
          fallback: 'Çıkış yapılamadı. Lütfen tekrar deneyin.',
        ),
      );
    }
  }

  /// Provider kapatıldığında dinleyicileri serbest bırakır.
  void dispose() {
    _subscription.cancel();
    _stateController.close();
  }

  /// Auth kullanıcısına karşılık gelen `users/{uid}` profilini okur.
  /// Profil yoksa (yarım kayıt) veya okunamazsa oturum kapalı sayılır.
  Future<AppUser?> _loadProfile(User? user) async {
    if (user == null) return null;
    try {
      final DocumentSnapshot<Map<String, dynamic>> doc = await _users
          .doc(user.uid)
          .get();
      if (!doc.exists) return null;
      return AppUser.fromMap(doc.id, doc.data()!);
    } catch (_) {
      return null;
    }
  }

  void _emit(AppUser? user) {
    _isInitialized = true;
    _currentUser = user;
    if (!_stateController.isClosed) _stateController.add(user);
  }

  /// Profili yazılamayan Auth hesabını siler; silinemezse en azından oturumu
  /// kapatır.
  Future<void> _deleteAuthUserQuietly(User? user) async {
    if (user == null) return;
    try {
      await user.delete();
    } catch (_) {
      await _auth.signOut();
    }
  }
}
