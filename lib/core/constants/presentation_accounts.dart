/// Sunum (demo) için gerçek Firebase'deki hesaplar.
///
/// `tool/demo_data/seed_demo_data.py` bu hesapları ve örnek verilerini
/// oluşturur; ayrıntılar `docs/demo_senaryosu.md` içindedir. Giriş ekranında
/// "Sunum hesapları" kartı bu listeden doldurulur (bkz.
/// `AppConfig.showPresentationAccounts`).
class PresentationAccount {
  const PresentationAccount({
    required this.fullName,
    required this.roleLabel,
    required this.email,
    required this.isLandlord,
  });

  final String fullName;
  final String roleLabel;
  final String email;
  final bool isLandlord;
}

abstract final class PresentationAccounts {
  /// Yalnızca demo hesaplarının ortak şifresi (gerçek kullanıcı hesabı değil).
  static const String password = 'Demo2026!';

  static const List<PresentationAccount> all = [
    PresentationAccount(
      fullName: 'Selin Arslan',
      roleLabel: 'Ev Sahibi',
      email: 'demo.evsahibi@example.com',
      isLandlord: true,
    ),
    PresentationAccount(
      fullName: 'Can Öztürk',
      roleLabel: 'Kiracı',
      email: 'demo.kiraci@example.com',
      isLandlord: false,
    ),
  ];
}
