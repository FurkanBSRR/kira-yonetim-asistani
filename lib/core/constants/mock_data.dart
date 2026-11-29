/// Faz 1 arayüz geliştirmesi için sahte (mock) veriler.
///
/// Alan isimleri CLAUDE.md'deki Firestore şemasıyla birebir aynıdır; böylece
/// ileride model sınıfları `fromMap` ile bu verileri doğrudan okuyabilir ve
/// Firebase'e geçişte yalnızca veri kaynağı değişir.
///
/// Not: TC Kimlik No ve IBAN değerleri format/kontrol hanesi açısından geçerli
/// ancak tamamen kurgusaldır.
class MockData {
  MockData._();

  // ---------------------------------------------------------------------------
  // Sabit seçenekler
  // ---------------------------------------------------------------------------

  /// Sihirbazda tek tıkla seçilebilen hazır özel şartlar.
  static const List<String> predefinedSpecialTerms = [
    'Alt kiralama yapılamaz',
    'Aidat kiracıya aittir',
    'Ev boyalı teslim edildi',
    'Evcil hayvan izni',
    'Kiracı, mülkü tahliye ederken boyalı teslim edecektir',
    'Ev sahibinin yazılı izni olmadan tadilat yapılamaz',
    'Faturalar kiracı adına açılacaktır',
  ];

  /// Mülk tipleri (Firestore değeri → ekranda görünen Türkçe ad).
  static const Map<String, String> propertyTypes = {
    'apartment': 'Daire',
    'detachedHouse': 'Müstakil Ev',
    'villa': 'Villa',
    'office': 'İşyeri / Ofis',
    'shop': 'Dükkan',
  };

  /// Ödeme yöntemleri (Firestore değeri → ekranda görünen Türkçe ad).
  static const Map<String, String> paymentMethods = {
    'bankTransfer': 'Banka Havalesi / EFT',
    'cash': 'Elden Nakit',
  };

  /// Sözleşme durumları (Firestore değeri → ekranda görünen Türkçe ad).
  static const Map<String, String> contractStatuses = {
    'draft': 'Taslak',
    'pending': 'İmza Bekliyor',
    'active': 'Aktif',
    'expired': 'Süresi Doldu',
  };

  /// Kullanıcı rolleri (Firestore değeri → ekranda görünen Türkçe ad).
  static const Map<String, String> userRoles = {
    'landlord': 'Ev Sahibi',
    'tenant': 'Kiracı',
  };

  /// Sihirbazda öneri olarak sunulacak yaygın demirbaşlar.
  static const List<String> commonInventoryItems = [
    'Kombi',
    'Ankastre fırın',
    'Ankastre ocak',
    'Davlumbaz',
    'Bulaşık makinesi',
    'Çamaşır makinesi',
    'Buzdolabı',
    'Klima',
    'Mutfak dolapları',
    'Gömme dolap',
    'Perde / stor',
    'Avize / aydınlatma',
    'Duşakabin',
  ];

  // ---------------------------------------------------------------------------
  // Kullanıcılar: users/{userId}
  // ---------------------------------------------------------------------------

  static const String landlordAhmetId = 'user_landlord_001';
  static const String landlordAyseId = 'user_landlord_002';
  static const String tenantMehmetId = 'user_tenant_001';
  static const String tenantZeynepId = 'user_tenant_002';
  static const String tenantEmreId = 'user_tenant_003';

  static final List<Map<String, dynamic>> users = [
    {
      'id': landlordAhmetId,
      'fullName': 'Ahmet Yılmaz',
      'email': 'ahmet.yilmaz@example.com',
      'tcNo': '12345678950',
      'phone': '+90 532 111 22 33',
      'role': 'landlord',
      'createdAt': DateTime(2025, 1, 10, 9, 30),
    },
    {
      'id': landlordAyseId,
      'fullName': 'Ayşe Kaya',
      'email': 'ayse.kaya@example.com',
      'tcNo': '23456789138',
      'phone': '+90 541 222 33 44',
      'role': 'landlord',
      'createdAt': DateTime(2025, 4, 2, 14, 15),
    },
    {
      'id': tenantMehmetId,
      'fullName': 'Mehmet Demir',
      'email': 'mehmet.demir@example.com',
      'tcNo': '34567891238',
      'phone': '+90 555 333 44 55',
      'role': 'tenant',
      'createdAt': DateTime(2025, 2, 18, 11, 0),
    },
    {
      'id': tenantZeynepId,
      'fullName': 'Zeynep Şahin',
      'email': 'zeynep.sahin@example.com',
      'tcNo': '45678912316',
      'phone': '+90 505 444 55 66',
      'role': 'tenant',
      'createdAt': DateTime(2025, 6, 5, 16, 45),
    },
    {
      'id': tenantEmreId,
      'fullName': 'Emre Öztürk',
      'email': 'emre.ozturk@example.com',
      'tcNo': '56789123416',
      'phone': '+90 533 555 66 77',
      'role': 'tenant',
      'createdAt': DateTime(2026, 10, 20, 10, 20),
    },
  ];

  /// Arayüzde "giriş yapmış" kabul edilecek varsayılan kullanıcılar.
  static Map<String, dynamic> get currentLandlord => users.first;
  static Map<String, dynamic> get currentTenant =>
      users.firstWhere((u) => u['id'] == tenantMehmetId);

  // ---------------------------------------------------------------------------
  // Sözleşmeler: contracts/{contractId}
  // Tüm örneklerde depositAmount <= monthlyRent * 3 kuralına uyulmuştur.
  // ---------------------------------------------------------------------------

  static final List<Map<String, dynamic>> contracts = [
    // 1) Aktif sözleşme: imzalı ve kilitli.
    {
      'id': 'contract_001',
      'landlordId': landlordAhmetId,
      'tenantId': tenantMehmetId,
      'tenantEmail': 'mehmet.demir@example.com',
      'propertyAddress':
          'Caferağa Mah. Moda Cad. No: 42 D: 5, Kadıköy / İstanbul',
      'propertyType': 'apartment',
      'daskPolicyNo': '34-0012-5678912',
      'monthlyRent': 25000.0,
      'yearlyRent': 300000.0,
      'depositAmount': 50000.0,
      'landlordIban': 'TR180006200119000006672315',
      'paymentMethod': 'bankTransfer',
      'paymentDay': 5,
      'startDate': DateTime(2026, 3, 1),
      'endDate': DateTime(2027, 3, 1),
      'inventoryList': [
        'Kombi',
        'Ankastre fırın',
        'Ankastre ocak',
        'Bulaşık makinesi',
        'Gömme dolap',
      ],
      'specialTerms': [
        'Alt kiralama yapılamaz',
        'Aidat kiracıya aittir',
        'Ev boyalı teslim edildi',
      ],
      'status': 'active',
      'landlordSignUrl':
          'https://example.com/signatures/contract_001_landlord.png',
      'tenantSignUrl': 'https://example.com/signatures/contract_001_tenant.png',
      'createdAt': DateTime(2026, 2, 20, 13, 10),
    },
    // 2) Aktif sözleşme: bitişine 1 aydan az kalmış (hatırlatıcı testi için).
    {
      'id': 'contract_002',
      'landlordId': landlordAyseId,
      'tenantId': tenantZeynepId,
      'tenantEmail': 'zeynep.sahin@example.com',
      'propertyAddress':
          'Kazımdirik Mah. 372/1 Sok. No: 8 D: 3, Bornova / İzmir',
      'propertyType': 'apartment',
      'daskPolicyNo': '35-0098-1234567',
      'monthlyRent': 17500.0,
      'yearlyRent': 210000.0,
      'depositAmount': 35000.0,
      'landlordIban': 'TR440001000201000012345678',
      'paymentMethod': 'bankTransfer',
      'paymentDay': 1,
      'startDate': DateTime(2026, 1, 1),
      'endDate': DateTime(2026, 12, 31),
      'inventoryList': ['Kombi', 'Klima', 'Buzdolabı', 'Çamaşır makinesi'],
      'specialTerms': [
        'Evcil hayvan izni',
        'Faturalar kiracı adına açılacaktır',
        'Kedi bakımı nedeniyle oluşabilecek hasarlar kiracıya aittir.',
      ],
      'status': 'active',
      'landlordSignUrl':
          'https://example.com/signatures/contract_002_landlord.png',
      'tenantSignUrl': 'https://example.com/signatures/contract_002_tenant.png',
      'createdAt': DateTime(2025, 12, 15, 10, 0),
    },
    // 3) İmza bekleyen sözleşme: ev sahibi imzaladı, kiracı bekleniyor.
    {
      'id': 'contract_003',
      'landlordId': landlordAhmetId,
      'tenantId': tenantEmreId,
      'tenantEmail': 'emre.ozturk@example.com',
      'propertyAddress':
          'Kızılay Mah. Atatürk Bulvarı No: 112 D: 9, Çankaya / Ankara',
      'propertyType': 'office',
      'daskPolicyNo': null,
      'monthlyRent': 18000.0,
      'yearlyRent': 216000.0,
      'depositAmount': 54000.0,
      'landlordIban': 'TR180006200119000006672315',
      'paymentMethod': 'bankTransfer',
      'paymentDay': 10,
      'startDate': DateTime(2026, 12, 15),
      'endDate': DateTime(2027, 12, 15),
      'inventoryList': ['Klima', 'Avize / aydınlatma'],
      'specialTerms': [
        'Alt kiralama yapılamaz',
        'Ev sahibinin yazılı izni olmadan tadilat yapılamaz',
      ],
      'status': 'pending',
      'landlordSignUrl':
          'https://example.com/signatures/contract_003_landlord.png',
      'tenantSignUrl': null,
      'createdAt': DateTime(2026, 11, 25, 17, 40),
    },
    // 4) Taslak sözleşme: henüz kiracı atanmadı, imza yok.
    {
      'id': 'contract_004',
      'landlordId': landlordAhmetId,
      'tenantId': null,
      'tenantEmail': 'kiraci.adayi@example.com',
      'propertyAddress':
          'Bostanlı Mah. Cemal Gürsel Cad. No: 210 D: 2, Karşıyaka / İzmir',
      'propertyType': 'apartment',
      'daskPolicyNo': '35-0045-7654321',
      'monthlyRent': 15000.0,
      'yearlyRent': 180000.0,
      'depositAmount': 30000.0,
      'landlordIban': 'TR180006200119000006672315',
      'paymentMethod': 'cash',
      'paymentDay': 15,
      'startDate': DateTime(2027, 1, 1),
      'endDate': DateTime(2028, 1, 1),
      'inventoryList': ['Kombi', 'Mutfak dolapları', 'Perde / stor'],
      'specialTerms': ['Aidat kiracıya aittir'],
      'status': 'draft',
      'landlordSignUrl': null,
      'tenantSignUrl': null,
      'createdAt': DateTime(2026, 11, 28, 20, 5),
    },
    // 5) Süresi dolmuş sözleşme.
    {
      'id': 'contract_005',
      'landlordId': landlordAyseId,
      'tenantId': tenantMehmetId,
      'tenantEmail': 'mehmet.demir@example.com',
      'propertyAddress':
          'Sinanpaşa Mah. Ihlamurdere Cad. No: 15 D: 4, Beşiktaş / İstanbul',
      'propertyType': 'apartment',
      'daskPolicyNo': '34-0077-2468135',
      'monthlyRent': 22000.0,
      'yearlyRent': 264000.0,
      'depositAmount': 44000.0,
      'landlordIban': 'TR290006400000112345678901',
      'paymentMethod': 'bankTransfer',
      'paymentDay': 3,
      'startDate': DateTime(2025, 2, 1),
      'endDate': DateTime(2026, 2, 1),
      'inventoryList': ['Kombi', 'Duşakabin'],
      'specialTerms': [
        'Alt kiralama yapılamaz',
        'Kiracı, mülkü tahliye ederken boyalı teslim edecektir',
      ],
      'status': 'expired',
      'landlordSignUrl':
          'https://example.com/signatures/contract_005_landlord.png',
      'tenantSignUrl': 'https://example.com/signatures/contract_005_tenant.png',
      'createdAt': DateTime(2025, 1, 20, 9, 0),
    },
  ];

  /// Ev sahibine ait sözleşmeler.
  static List<Map<String, dynamic>> contractsForLandlord(String landlordId) =>
      contracts.where((c) => c['landlordId'] == landlordId).toList();

  /// Kiracıya ait sözleşmeler (tenantId veya tenantEmail eşleşmesi).
  static List<Map<String, dynamic>> contractsForTenant({
    required String tenantId,
    required String tenantEmail,
  }) => contracts
      .where(
        (c) => c['tenantId'] == tenantId || c['tenantEmail'] == tenantEmail,
      )
      .toList();

  /// ID'ye göre kullanıcı bulur; bulunamazsa null döner.
  static Map<String, dynamic>? userById(String? userId) {
    if (userId == null) return null;
    for (final user in users) {
      if (user['id'] == userId) return user;
    }
    return null;
  }
}
