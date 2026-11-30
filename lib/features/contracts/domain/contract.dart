import 'package:cloud_firestore/cloud_firestore.dart';

/// Sözleşme durum akışı: draft → pending → active → expired.
enum ContractStatus {
  draft('draft', 'Taslak'),
  pending('pending', 'İmza Bekliyor'),
  active('active', 'Aktif'),
  expired('expired', 'Süresi Doldu');

  const ContractStatus(this.value, this.label);

  final String value;
  final String label;

  static ContractStatus fromValue(String value) => values.firstWhere(
    (e) => e.value == value,
    orElse: () => throw ArgumentError('Unknown contract status: $value'),
  );
}

enum PropertyType {
  apartment('apartment', 'Daire'),
  detachedHouse('detachedHouse', 'Müstakil Ev'),
  villa('villa', 'Villa'),
  office('office', 'İşyeri / Ofis'),
  shop('shop', 'Dükkan');

  const PropertyType(this.value, this.label);

  final String value;
  final String label;

  static PropertyType fromValue(String value) => values.firstWhere(
    (e) => e.value == value,
    orElse: () => throw ArgumentError('Unknown property type: $value'),
  );
}

enum PaymentMethod {
  bankTransfer('bankTransfer', 'Banka Havalesi / EFT'),
  cash('cash', 'Elden Nakit');

  const PaymentMethod(this.value, this.label);

  final String value;
  final String label;

  static PaymentMethod fromValue(String value) => values.firstWhere(
    (e) => e.value == value,
    orElse: () => throw ArgumentError('Unknown payment method: $value'),
  );
}

/// `contracts/{contractId}` belgesinin uygulama içindeki karşılığı.
class Contract {
  /// [tenantEmail] her zaman `trim()` + küçük harfe çevrilerek saklanır;
  /// böylece kiracı eşleşmesi büyük/küçük harften etkilenmez.
  Contract({
    required this.id,
    required this.landlordId,
    this.tenantId,
    required String tenantEmail,
    required this.propertyAddress,
    required this.propertyType,
    this.daskPolicyNo,
    required this.monthlyRent,
    required this.depositAmount,
    required this.landlordIban,
    required this.paymentMethod,
    required this.paymentDay,
    required this.startDate,
    required this.endDate,
    List<String> inventoryList = const [],
    List<String> specialTerms = const [],
    required this.status,
    this.landlordSignUrl,
    this.tenantSignUrl,
    this.tenantSignedAt,
    this.landlordSignedAt,
    this.landlordName,
    this.landlordTcNo,
    this.landlordPhone,
    this.tenantName,
    this.tenantTcNo,
    this.tenantPhone,
    this.tenantObjection,
    this.objectedAt,
    required this.createdAt,
  }) : tenantEmail = normalizeEmail(tenantEmail),
       inventoryList = List.unmodifiable(inventoryList),
       specialTerms = List.unmodifiable(specialTerms);

  /// Firestore belge kimliği. Yeni (henüz kaydedilmemiş) sözleşmede boştur.
  final String id;
  final String landlordId;

  /// Kiracı uygulamada sözleşmeyi imzaladığında (Faz 2) doldurulur.
  final String? tenantId;
  final String tenantEmail;
  final String propertyAddress;
  final PropertyType propertyType;
  final String? daskPolicyNo;
  final double monthlyRent;
  final double depositAmount;

  /// Boşluksuz, büyük harfli IBAN (ör. `TR180006200119000006672315`).
  final String landlordIban;
  final PaymentMethod paymentMethod;
  final int paymentDay;
  final DateTime startDate;
  final DateTime endDate;
  final List<String> inventoryList;
  final List<String> specialTerms;
  final ContractStatus status;

  /// İmza resminin adresi: base64 `data:` adresi veya `https:` adresi.
  final String? landlordSignUrl;
  final String? tenantSignUrl;

  /// İmza zamanları. Firebase adımında sunucuda
  /// (`FieldValue.serverTimestamp()`) yazılacak.
  final DateTime? tenantSignedAt;
  final DateTime? landlordSignedAt;

  /// Ev sahibinin profilinden kopyalanan bilgiler. Her taslak kaydında ve
  /// kiracıya gönderirken güncel profilden yeniden yazılır; `pending`
  /// olunca sözleşme kilitlendiği için sabitlenir. Eski sözleşmelerde boş
  /// olabilir.
  final String? landlordName;
  final String? landlordTcNo;
  final String? landlordPhone;

  /// Kiracının profilinden imza anında kopyalanan bilgiler. Kiracı
  /// imzalamadıysa (veya eski sözleşmelerde) boştur.
  final String? tenantName;
  final String? tenantTcNo;
  final String? tenantPhone;

  /// Kiracının imzalamak yerine yazdığı itiraz notu. İtiraz edilen sözleşme
  /// taslağa döner; ev sahibi notu görüp düzeltir ve yeniden gönderir.
  /// Yeniden gönderilince (`pending`) temizlenir.
  final String? tenantObjection;
  final DateTime? objectedAt;
  final DateTime createdAt;

  /// Yıllık kira her zaman aylık kiradan hesaplanır.
  double get yearlyRent => monthlyRent * 12;

  /// Yalnızca taslaklar düzenlenebilir; gönderilen/aktif sözleşmeler kilitlidir.
  bool get isEditable => status == ContractStatus.draft;

  bool get isTenantSigned => tenantSignUrl != null;
  bool get isLandlordSigned => landlordSignUrl != null;

  /// Ev sahibi, kiracı imzalamadan önce `pending` sözleşmeyi taslağa
  /// döndürebilir ("Geri çek").
  bool get canWithdraw => status == ContractStatus.pending && !isTenantSigned;

  /// Kiracı bu sözleşmeye itiraz etmiş ve ev sahibi henüz yeniden
  /// göndermemiş.
  bool get hasObjection => tenantObjection != null;

  static String normalizeEmail(String email) => email.trim().toLowerCase();

  factory Contract.fromMap(String id, Map<String, dynamic> map) {
    return Contract(
      id: id,
      landlordId: map['landlordId'] as String,
      tenantId: map['tenantId'] as String?,
      tenantEmail: map['tenantEmail'] as String,
      propertyAddress: map['propertyAddress'] as String,
      propertyType: PropertyType.fromValue(map['propertyType'] as String),
      daskPolicyNo: map['daskPolicyNo'] as String?,
      monthlyRent: (map['monthlyRent'] as num).toDouble(),
      depositAmount: (map['depositAmount'] as num).toDouble(),
      landlordIban: map['landlordIban'] as String,
      paymentMethod: PaymentMethod.fromValue(map['paymentMethod'] as String),
      paymentDay: (map['paymentDay'] as num).toInt(),
      startDate: _parseDate(map['startDate']),
      endDate: _parseDate(map['endDate']),
      inventoryList: List<String>.from(map['inventoryList'] as List? ?? []),
      specialTerms: List<String>.from(map['specialTerms'] as List? ?? []),
      status: ContractStatus.fromValue(map['status'] as String),
      landlordSignUrl: map['landlordSignUrl'] as String?,
      tenantSignUrl: map['tenantSignUrl'] as String?,
      tenantSignedAt: _parseOptionalDate(map['tenantSignedAt']),
      landlordSignedAt: _parseOptionalDate(map['landlordSignedAt']),
      landlordName: map['landlordName'] as String?,
      landlordTcNo: map['landlordTcNo'] as String?,
      landlordPhone: map['landlordPhone'] as String?,
      tenantName: map['tenantName'] as String?,
      tenantTcNo: map['tenantTcNo'] as String?,
      tenantPhone: map['tenantPhone'] as String?,
      tenantObjection: map['tenantObjection'] as String?,
      objectedAt: _parseOptionalDate(map['objectedAt']),
      createdAt: _parseDate(map['createdAt']),
    );
  }

  /// Firestore'a yazılacak alanlar (şemadaki sırayla). `id` dahil değildir.
  ///
  /// `tenantSignedAt` / `landlordSignedAt` bilerek yazılmaz: bu tarihleri
  /// istemci değil sunucu yazacak (`FieldValue.serverTimestamp()`). Taraf
  /// bilgileri (`landlordName`, `tenantTcNo` vb.) de henüz yazılmaz. Firebase
  /// adımında bu alanlar eklenecek; güvenlik kurallarının `hasOnly` listesi
  /// ve profil doğrulaması (`get()`) da o adımda güncellenecek.
  Map<String, dynamic> toMap() {
    return {
      'landlordId': landlordId,
      'tenantId': tenantId,
      'tenantEmail': tenantEmail,
      'propertyAddress': propertyAddress,
      'propertyType': propertyType.value,
      'daskPolicyNo': daskPolicyNo,
      'monthlyRent': monthlyRent,
      'yearlyRent': yearlyRent,
      'depositAmount': depositAmount,
      'landlordIban': landlordIban,
      'paymentMethod': paymentMethod.value,
      'paymentDay': paymentDay,
      'startDate': startDate,
      'endDate': endDate,
      'inventoryList': inventoryList,
      'specialTerms': specialTerms,
      'status': status.value,
      'landlordSignUrl': landlordSignUrl,
      'tenantSignUrl': tenantSignUrl,
      'createdAt': createdAt,
    };
  }

  /// Not: null olabilen alanlar (ör. [tenantId]) bu metotla null'a
  /// çekilemez; gerekirse yeni bir [Contract] oluşturun. İstisna: itiraz
  /// notu [clearObjection] ile temizlenir.
  Contract copyWith({
    String? id,
    String? tenantId,
    ContractStatus? status,
    String? landlordSignUrl,
    String? tenantSignUrl,
    DateTime? tenantSignedAt,
    DateTime? landlordSignedAt,
    String? landlordName,
    String? landlordTcNo,
    String? landlordPhone,
    String? tenantName,
    String? tenantTcNo,
    String? tenantPhone,
    String? tenantObjection,
    DateTime? objectedAt,
    bool clearObjection = false,
  }) {
    return Contract(
      id: id ?? this.id,
      landlordId: landlordId,
      tenantId: tenantId ?? this.tenantId,
      tenantEmail: tenantEmail,
      propertyAddress: propertyAddress,
      propertyType: propertyType,
      daskPolicyNo: daskPolicyNo,
      monthlyRent: monthlyRent,
      depositAmount: depositAmount,
      landlordIban: landlordIban,
      paymentMethod: paymentMethod,
      paymentDay: paymentDay,
      startDate: startDate,
      endDate: endDate,
      inventoryList: inventoryList,
      specialTerms: specialTerms,
      status: status ?? this.status,
      landlordSignUrl: landlordSignUrl ?? this.landlordSignUrl,
      tenantSignUrl: tenantSignUrl ?? this.tenantSignUrl,
      tenantSignedAt: tenantSignedAt ?? this.tenantSignedAt,
      landlordSignedAt: landlordSignedAt ?? this.landlordSignedAt,
      landlordName: landlordName ?? this.landlordName,
      landlordTcNo: landlordTcNo ?? this.landlordTcNo,
      landlordPhone: landlordPhone ?? this.landlordPhone,
      tenantName: tenantName ?? this.tenantName,
      tenantTcNo: tenantTcNo ?? this.tenantTcNo,
      tenantPhone: tenantPhone ?? this.tenantPhone,
      tenantObjection: clearObjection
          ? null
          : tenantObjection ?? this.tenantObjection,
      objectedAt: clearObjection ? null : objectedAt ?? this.objectedAt,
      createdAt: createdAt,
    );
  }

  /// Firestore `Timestamp`, `DateTime` (mock) ve ISO metin kabul edilir.
  static DateTime _parseDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.parse(value);
    throw ArgumentError('Unsupported date value: $value');
  }

  static DateTime? _parseOptionalDate(Object? value) =>
      value == null ? null : _parseDate(value);
}
