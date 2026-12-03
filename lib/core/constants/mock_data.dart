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
      // Hem ev sahibi hem kiracı: rol geçişini denemek için.
      'roles': ['landlord', 'tenant'],
      'createdAt': DateTime(2025, 1, 10, 9, 30),
    },
    {
      'id': landlordAyseId,
      'fullName': 'Ayşe Kaya',
      'email': 'ayse.kaya@example.com',
      'tcNo': '23456789138',
      'phone': '+90 541 222 33 44',
      'roles': ['landlord'],
      'createdAt': DateTime(2025, 4, 2, 14, 15),
    },
    {
      'id': tenantMehmetId,
      'fullName': 'Mehmet Demir',
      'email': 'mehmet.demir@example.com',
      'tcNo': '34567891238',
      'phone': '+90 555 333 44 55',
      'roles': ['tenant'],
      'createdAt': DateTime(2025, 2, 18, 11, 0),
    },
    {
      'id': tenantZeynepId,
      'fullName': 'Zeynep Şahin',
      'email': 'zeynep.sahin@example.com',
      'tcNo': '45678912316',
      'phone': '+90 505 444 55 66',
      'roles': ['tenant'],
      'createdAt': DateTime(2025, 6, 5, 16, 45),
    },
    {
      'id': tenantEmreId,
      'fullName': 'Emre Öztürk',
      'email': 'emre.ozturk@example.com',
      'tcNo': '56789123416',
      'phone': '+90 533 555 66 77',
      'roles': ['tenant'],
      'createdAt': DateTime(2026, 10, 20, 10, 20),
    },
  ];

  /// Arayüzde "giriş yapmış" kabul edilecek varsayılan kullanıcılar.
  static Map<String, dynamic> get currentLandlord => users.first;
  static Map<String, dynamic> get currentTenant =>
      users.firstWhere((u) => u['id'] == tenantMehmetId);

  /// Örnek kiracı imzası: 300×100 şeffaf PNG, base64 `data:` adresi.
  /// İmzayı gösteren kod hem `data:` hem `https:` adreslerini destekler;
  /// diğer örneklerdeki `https://example.com/...` adresleri ise bilerek
  /// yüklenemeyen adreslerdir ("İmza görüntülenemedi" durumu için).
  static const String sampleTenantSignatureDataUrl =
      'data:image/png;base64,'
      'iVBORw0KGgoAAAANSUhEUgAAASwAAABkCAYAAAA8AQ3AAAACD0lEQVR42u3dy5EC'
      'MQxFUfbEMaGQf0iwmjUUxm096ZwqthTjti7d/OZ2AwAAAAAAAAAAAAAAAAAAAAAA'
      'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGOD+93j+36wGUDZQ725WCygfKuEC4kIl'
      'XPvW20rt38tWrMkBXt0cVvb3TwpWcd8TrTVuHKqd92WgDNWJNbW+YQe98v12HCqX'
      'jXsj5epArJxtLQ5W1ftOD5WpFitnW0VDPWF4BYojAZmw2U4OVbehFiqOh6Pzxqsy'
      'WMlDLlKUC0a3jVh1uJIGX6goH4rOly0pMRAqYobLY5pzplgtDEJFbBi6vM6SfEZ4'
      'xd/gIwm0CULK5p3yDtzODw+LFC3OXhJfC+q4R3Z9n1SoaHWpVTkKkz9D5rt5TQ6q'
      'YPWPw9ShEynBEquwaBm87wOmFEIwJlano2EIES2PLSJaQoVLQ7Eqf9bjrApnWR7T'
      'Za+jVLpPEK3hsfo0Mr/49U47G9ESq8vD5Z0tKBYLQ7ceLrsY0RKr0uGyazEsfm4Y'
      'EC2xAgJDIlZARFDECoiIllgBEdESKyAiWmIFHI3WytdHrChwJFo+6Ai0C5eVA8qH'
      'y0oBpeNlRQAAAIAFV/1TVO98A1HhEToQITcxMwxWaGaIpqyPXTh4aKyl6KQdDwUw'
      'ZJ7VBQgMrtdRAHETICA9dI4QAAAAAAAAAAAAAAAAAAAAfOgFkgDZ5VQdEy4AAAAA'
      'SUVORK5CYII=';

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
      'tenantSignedAt': DateTime(2026, 2, 21, 10, 15),
      'landlordSignedAt': DateTime(2026, 2, 21, 19, 40),
      ...partyInfo('landlord', landlordAhmetId),
      ...partyInfo('tenant', tenantMehmetId),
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
      'tenantSignedAt': DateTime(2025, 12, 16, 9, 5),
      'landlordSignedAt': DateTime(2025, 12, 16, 14, 30),
      ...partyInfo('landlord', landlordAyseId),
      ...partyInfo('tenant', tenantZeynepId),
      'createdAt': DateTime(2025, 12, 15, 10, 0),
    },
    // 3) İmza bekleyen sözleşme: kiracıya gönderildi, henüz kimse
    //    imzalamadı. İmza sırası: önce kiracı, sonra ev sahibi. tenantId
    //    kiracı imzalayınca dolar. Ev sahibi bu aşamada "Geri çek" ile
    //    taslağa döndürebilir.
    {
      'id': 'contract_003',
      'landlordId': landlordAhmetId,
      'tenantId': null,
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
      'landlordSignUrl': null,
      'tenantSignUrl': null,
      'tenantSignedAt': null,
      'landlordSignedAt': null,
      ...partyInfo('landlord', landlordAhmetId),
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
      'tenantSignedAt': null,
      'landlordSignedAt': null,
      ...partyInfo('landlord', landlordAhmetId),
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
      'tenantSignedAt': DateTime(2025, 1, 21, 11, 0),
      'landlordSignedAt': DateTime(2025, 1, 22, 8, 45),
      ...partyInfo('landlord', landlordAyseId),
      ...partyInfo('tenant', tenantMehmetId),
      'createdAt': DateTime(2025, 1, 20, 9, 0),
    },
    // 6) İmza bekleyen sözleşme: kiracı imzaladı, ev sahibinin imzası
    //    bekleniyor. Bu aşamada hiçbir madde değiştirilemez ve sözleşme
    //    geri çekilemez; ev sahibi yalnızca kendi imzasını ekleyebilir.
    {
      'id': 'contract_006',
      'landlordId': landlordAhmetId,
      'tenantId': tenantMehmetId,
      'tenantEmail': 'mehmet.demir@example.com',
      'propertyAddress':
          'Altunizade Mah. Kuşbakışı Cad. No: 27 D: 11, Üsküdar / İstanbul',
      'propertyType': 'apartment',
      'daskPolicyNo': '34-0105-9876543',
      'monthlyRent': 30000.0,
      'yearlyRent': 360000.0,
      'depositAmount': 60000.0,
      'landlordIban': 'TR180006200119000006672315',
      'paymentMethod': 'bankTransfer',
      'paymentDay': 7,
      'startDate': DateTime(2027, 1, 1),
      'endDate': DateTime(2028, 1, 1),
      'inventoryList': ['Kombi', 'Ankastre fırın', 'Klima', 'Duşakabin'],
      'specialTerms': [
        'Alt kiralama yapılamaz',
        'Aidat kiracıya aittir',
        'Ev sahibinin yazılı izni olmadan tadilat yapılamaz',
      ],
      'status': 'pending',
      'landlordSignUrl': null,
      'tenantSignUrl': sampleTenantSignatureDataUrl,
      'tenantSignedAt': DateTime(2026, 11, 29, 18, 20),
      'landlordSignedAt': null,
      ...partyInfo('landlord', landlordAhmetId),
      ...partyInfo('tenant', tenantMehmetId),
      'createdAt': DateTime(2026, 11, 27, 12, 30),
    },
  ];

  // ---------------------------------------------------------------------------
  // Tahliye taahhütnameleri: eviction_commitments/{contractId}
  // Belge kimliği sözleşme kimliğiyle aynıdır (sözleşme başına bir taahhüt).
  // İsteğe bağlıdır: aktif sözleşmede ev sahibi talep eder, kiracı imzalar
  // veya itiraz eder. Talep, kiracının taşınmasından 30 gün sonra açılabilir.
  // - contract_002 (Ayşe → Zeynep): imzalanmış taahhüt.
  // - contract_001 (Ahmet → Mehmet): talep yok; ev sahibinin talep açıp
  //   kiracının imzalaması / itiraz etmesi akışını denemek için.
  // ---------------------------------------------------------------------------

  static final List<Map<String, dynamic>> evictionCommitments = [
    {
      'contractId': 'contract_002',
      'status': 'signed',
      // Kira 01.01.2026'da başladı; talep 30 günlük süreden sonra açıldı.
      'evictionDate': DateTime(2026, 12, 31),
      'requestedAt': DateTime(2026, 2, 2, 9, 30),
      // Önce ev sahibi (talebi gönderirken), sonra kiracı imzaladı.
      'landlordSignUrl': sampleTenantSignatureDataUrl,
      'landlordSignedAt': DateTime(2026, 2, 2, 9, 30),
      'commitmentDate': DateTime(2026, 2, 3, 18, 10),
      'tenantSignUrl': sampleTenantSignatureDataUrl,
      'objection': null,
      'objectedAt': null,
      'createdAt': DateTime(2026, 2, 2, 9, 30),
    },
  ];

  // ---------------------------------------------------------------------------
  // Ödemeler: contracts/{id}/payments/{monthId} ve contracts/{id}/receipts/{id}
  // Kısmi ödeme yoktur; dekont kira tutarının katıdır (1–6 ay). Örnekler
  // tüm durumları gösterir:
  // - contract_001 (Ahmet → Mehmet, 25.000 ₺, ödeme günü 5): Mart tek ay;
  //   Nisan+Mayıs tek dekontla peşin; Haziran elden; Temmuz önce reddedilen
  //   sonra onaylanan dekont; Ağustos–Eylül onaylı; Ekim eksik ödeme
  //   (20.000 ₺ geldi, 5.000 ₺ kaldı); Kasım onay bekliyor; Aralık ödenmedi.
  // - contract_002 (Ayşe → Zeynep, 17.500 ₺, ödeme günü 1): Ocak–Kasım
  //   ödendi; Aralık gecikti.
  // Dekont görselleri örnek PNG'dir.
  // ---------------------------------------------------------------------------

  static Map<String, dynamic> _receipt({
    required double amount,
    required List<String> months,
    required String status,
    required DateTime uploadedAt,
    DateTime? reviewedAt,
    double? receivedAmount,
    String? note,
    String? topUpOf,
  }) {
    return {
      'amount': amount,
      'monthIds': months,
      'receiptUrl': sampleTenantSignatureDataUrl,
      'status': status,
      'receivedAmount': receivedAmount,
      'remainingAmount': receivedAmount == null
          ? null
          : amount - receivedAmount,
      'topUpOf': topUpOf,
      'note': note,
      'uploadedAt': uploadedAt,
      'reviewedAt': reviewedAt,
    };
  }

  static Map<String, dynamic> _month({
    required DateTime dueDate,
    required double amount,
    required String status,
    String? receiptId,
    DateTime? paidAt,
  }) {
    return {
      'dueDate': dueDate,
      'amount': amount,
      'status': status,
      'receiptId': receiptId,
      'paidAt': paidAt,
    };
  }

  static String _monthId(int year, int month) =>
      '$year-${month.toString().padLeft(2, '0')}';

  /// contractId → receiptId → dekont.
  static final Map<String, Map<String, Map<String, dynamic>>> receipts = {
    'contract_001': {
      'r001_03': _receipt(
        amount: 25000,
        months: ['2026-03'],
        status: 'confirmed',
        uploadedAt: DateTime(2026, 3, 4, 10, 0),
        reviewedAt: DateTime(2026, 3, 4, 18, 0),
      ),
      'r001_04': _receipt(
        amount: 50000,
        months: ['2026-04', '2026-05'],
        status: 'confirmed',
        uploadedAt: DateTime(2026, 4, 3, 9, 30),
        reviewedAt: DateTime(2026, 4, 3, 20, 15),
      ),
      'r001_07a': _receipt(
        amount: 25000,
        months: ['2026-07'],
        status: 'rejected',
        uploadedAt: DateTime(2026, 7, 3, 11, 0),
        reviewedAt: DateTime(2026, 7, 3, 19, 0),
        note:
            'Ödeme başka bir hesaba yapılmış görünüyor, IBAN\'ı kontrol edin.',
      ),
      'r001_07b': _receipt(
        amount: 25000,
        months: ['2026-07'],
        status: 'confirmed',
        uploadedAt: DateTime(2026, 7, 6, 10, 0),
        reviewedAt: DateTime(2026, 7, 6, 21, 0),
      ),
      'r001_08': _receipt(
        amount: 25000,
        months: ['2026-08'],
        status: 'confirmed',
        uploadedAt: DateTime(2026, 8, 5, 9, 0),
        reviewedAt: DateTime(2026, 8, 5, 12, 0),
      ),
      'r001_09': _receipt(
        amount: 25000,
        months: ['2026-09'],
        status: 'confirmed',
        uploadedAt: DateTime(2026, 9, 4, 9, 0),
        reviewedAt: DateTime(2026, 9, 4, 17, 0),
      ),
      'r001_10': _receipt(
        amount: 25000,
        months: ['2026-10'],
        status: 'short',
        uploadedAt: DateTime(2026, 10, 5, 8, 45),
        reviewedAt: DateTime(2026, 10, 5, 19, 30),
        receivedAmount: 20000,
        note: 'Hesabıma 20.000 ₺ geçti.',
      ),
      'r001_11': _receipt(
        amount: 25000,
        months: ['2026-11'],
        status: 'pending',
        uploadedAt: DateTime(2026, 11, 4, 10, 15),
      ),
    },
    'contract_002': {
      for (int m = 1; m <= 11; m++)
        'r002_${m.toString().padLeft(2, '0')}': _receipt(
          amount: 17500,
          months: [_monthId(2026, m)],
          status: 'confirmed',
          uploadedAt: DateTime(2026, m, 1, 9, 0),
          reviewedAt: DateTime(2026, m, 1, 18, 0),
        ),
    },
  };

  /// contractId → monthId → ay özeti. Belgesi olmayan ay ödenmemiştir.
  static final Map<String, Map<String, Map<String, dynamic>>> payments = {
    'contract_001': {
      '2026-03': _month(
        dueDate: DateTime(2026, 3, 5),
        amount: 25000,
        status: 'paid',
        receiptId: 'r001_03',
        paidAt: DateTime(2026, 3, 4, 18, 0),
      ),
      '2026-04': _month(
        dueDate: DateTime(2026, 4, 5),
        amount: 25000,
        status: 'paid',
        receiptId: 'r001_04',
        paidAt: DateTime(2026, 4, 3, 20, 15),
      ),
      '2026-05': _month(
        dueDate: DateTime(2026, 5, 5),
        amount: 25000,
        status: 'paid',
        receiptId: 'r001_04',
        paidAt: DateTime(2026, 4, 3, 20, 15),
      ),
      // Elden ödeme: dekont yok.
      '2026-06': _month(
        dueDate: DateTime(2026, 6, 5),
        amount: 25000,
        status: 'paid',
        paidAt: DateTime(2026, 6, 5, 14, 0),
      ),
      '2026-07': _month(
        dueDate: DateTime(2026, 7, 5),
        amount: 25000,
        status: 'paid',
        receiptId: 'r001_07b',
        paidAt: DateTime(2026, 7, 6, 21, 0),
      ),
      '2026-08': _month(
        dueDate: DateTime(2026, 8, 5),
        amount: 25000,
        status: 'paid',
        receiptId: 'r001_08',
        paidAt: DateTime(2026, 8, 5, 12, 0),
      ),
      '2026-09': _month(
        dueDate: DateTime(2026, 9, 5),
        amount: 25000,
        status: 'paid',
        receiptId: 'r001_09',
        paidAt: DateTime(2026, 9, 4, 17, 0),
      ),
      '2026-10': _month(
        dueDate: DateTime(2026, 10, 5),
        amount: 25000,
        status: 'short',
        receiptId: 'r001_10',
      ),
      '2026-11': _month(
        dueDate: DateTime(2026, 11, 5),
        amount: 25000,
        status: 'pending',
        receiptId: 'r001_11',
      ),
    },
    'contract_002': {
      for (int m = 1; m <= 11; m++)
        _monthId(2026, m): _month(
          dueDate: DateTime(2026, m, 1),
          amount: 17500,
          status: 'paid',
          receiptId: 'r002_${m.toString().padLeft(2, '0')}',
          paidAt: DateTime(2026, m, 1, 18, 0),
        ),
    },
  };

  /// Sözleşmeye kopyalanan taraf bilgileri (`landlordName`,
  /// `landlordTcNo`, `landlordPhone` veya `tenant…`): [users] listesindeki
  /// profilden üretilir, böylece mock veriler kendi içinde tutarlı kalır.
  static Map<String, dynamic> partyInfo(String party, String userId) {
    final Map<String, dynamic> user = userById(userId)!;
    return {
      '${party}Name': user['fullName'],
      '${party}TcNo': user['tcNo'],
      '${party}Phone': user['phone'],
    };
  }

  /// ID'ye göre kullanıcı bulur; bulunamazsa null döner.
  static Map<String, dynamic>? userById(String? userId) {
    if (userId == null) return null;
    for (final user in users) {
      if (user['id'] == userId) return user;
    }
    return null;
  }
}
