import 'package:cloud_firestore/cloud_firestore.dart';

/// Kullanıcı rolleri. `value` Firestore'a yazılan değer, `label` ekranda
/// görünen Türkçe addır.
enum UserRole {
  landlord('landlord', 'Ev Sahibi'),
  tenant('tenant', 'Kiracı');

  const UserRole(this.value, this.label);

  final String value;
  final String label;

  static UserRole fromValue(String value) {
    return UserRole.values.firstWhere(
      (role) => role.value == value,
      orElse: () => throw ArgumentError('Unknown user role: $value'),
    );
  }
}

/// `users/{userId}` belgesinin uygulama içindeki karşılığı.
///
/// Bir kullanıcı aynı anda hem ev sahibi hem kiracı olabilir. Roller kayıtta
/// değil, ilk girişte seçilir ([roles] boşsa rol seçim ekranı açılır) ve
/// sonradan yalnızca eklenebilir.
///
/// Şifre bilinçli olarak bu modelde YOKTUR: kimlik bilgileri yalnızca
/// kimlik doğrulama katmanında (Firebase Auth / MockAuthRepository) tutulur.
class AppUser {
  AppUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.tcNo,
    required this.phone,
    Set<UserRole> roles = const {},
    required this.createdAt,
  }) : roles = Set.unmodifiable(roles);

  /// Firestore belge kimliği (`users/{id}`). Belge alanlarına yazılmaz.
  final String id;
  final String fullName;
  final String email;
  final String tcNo;
  final String phone;
  final Set<UserRole> roles;
  final DateTime createdAt;

  bool get isLandlord => roles.contains(UserRole.landlord);
  bool get isTenant => roles.contains(UserRole.tenant);
  bool get hasBothRoles => isLandlord && isTenant;

  /// Henüz rol seçmemiş kullanıcı (yeni kayıt).
  bool get needsRoleSelection => roles.isEmpty;

  /// Rolleri, enum sırasıyla (önce ev sahibi) liste olarak döndürür.
  List<UserRole> get sortedRoles =>
      UserRole.values.where(roles.contains).toList();

  factory AppUser.fromMap(String id, Map<String, dynamic> map) {
    return AppUser(
      id: id,
      fullName: map['fullName'] as String,
      email: map['email'] as String,
      tcNo: map['tcNo'] as String,
      phone: map['phone'] as String,
      roles: (map['roles'] as List? ?? const [])
          .map((value) => UserRole.fromValue(value as String))
          .toSet(),
      createdAt: _parseDate(map['createdAt']),
    );
  }

  /// Firestore'a yazılacak alanlar (şemadaki sırayla). `id` ve şifre dahil
  /// değildir.
  Map<String, dynamic> toMap() {
    return {
      'fullName': fullName,
      'email': email,
      'tcNo': tcNo,
      'phone': phone,
      'roles': sortedRoles.map((role) => role.value).toList(),
      'createdAt': createdAt,
    };
  }

  AppUser copyWith({Set<UserRole>? roles}) {
    return AppUser(
      id: id,
      fullName: fullName,
      email: email,
      tcNo: tcNo,
      phone: phone,
      roles: roles ?? this.roles,
      createdAt: createdAt,
    );
  }

  /// Firestore `Timestamp`, `DateTime` (mock) ve ISO metin kabul edilir.
  static DateTime _parseDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.parse(value);
    throw ArgumentError('Unsupported createdAt value: $value');
  }
}
