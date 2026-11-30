import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/features/auth/domain/app_user.dart';

/// [MockData.users] içindeki kullanıcının profilini [AppUser] olarak döndürür.
AppUser mockUser(String userId) {
  final Map<String, dynamic> map = MockData.userById(userId)!;
  return AppUser.fromMap(userId, map);
}

/// Kiracı profili: [MockData] kullanıcısıysa onun bilgileriyle, değilse
/// örnek bilgilerle; e-posta verilen haliyle kullanılır (ör. büyük harfli
/// veya boşluklu e-postayı denemek için).
AppUser tenantProfile(String userId, String email) {
  final Map<String, dynamic>? base = MockData.userById(userId);
  return AppUser(
    id: userId,
    fullName: base?['fullName'] as String? ?? 'Test Kiracı',
    email: email,
    tcNo: base?['tcNo'] as String? ?? '10000000146',
    phone: base?['phone'] as String? ?? '+90 500 000 00 00',
    roles: const {UserRole.tenant},
    createdAt: DateTime(2026, 1, 1),
  );
}
