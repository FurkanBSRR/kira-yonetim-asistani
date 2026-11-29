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
/// Şifre bilinçli olarak bu modelde YOKTUR: kimlik bilgileri yalnızca
/// kimlik doğrulama katmanında (Firebase Auth / MockAuthRepository) tutulur.
class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.tcNo,
    required this.phone,
    required this.role,
    required this.createdAt,
  });

  /// Firestore belge kimliği (`users/{id}`). Belge alanlarına yazılmaz.
  final String id;
  final String fullName;
  final String email;
  final String tcNo;
  final String phone;
  final UserRole role;
  final DateTime createdAt;

  bool get isLandlord => role == UserRole.landlord;
  bool get isTenant => role == UserRole.tenant;

  factory AppUser.fromMap(String id, Map<String, dynamic> map) {
    return AppUser(
      id: id,
      fullName: map['fullName'] as String,
      email: map['email'] as String,
      tcNo: map['tcNo'] as String,
      phone: map['phone'] as String,
      role: UserRole.fromValue(map['role'] as String),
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
      'role': role.value,
      'createdAt': createdAt,
    };
  }

  /// Firebase'e geçildiğinde burada `Timestamp` dönüşümü de eklenecek.
  static DateTime _parseDate(Object? value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.parse(value);
    throw ArgumentError('Unsupported createdAt value: $value');
  }
}
