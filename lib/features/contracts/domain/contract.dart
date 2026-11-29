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
  final String? landlordSignUrl;
  final String? tenantSignUrl;
  final DateTime createdAt;

  /// Yıllık kira her zaman aylık kiradan hesaplanır.
  double get yearlyRent => monthlyRent * 12;

  /// Yalnızca taslaklar düzenlenebilir; gönderilen/aktif sözleşmeler kilitlidir.
  bool get isEditable => status == ContractStatus.draft;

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
      createdAt: _parseDate(map['createdAt']),
    );
  }

  /// Firestore'a yazılacak alanlar (şemadaki sırayla). `id` dahil değildir.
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
  /// çekilemez; gerekirse yeni bir [Contract] oluşturun.
  Contract copyWith({
    String? id,
    String? tenantId,
    ContractStatus? status,
    String? landlordSignUrl,
    String? tenantSignUrl,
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
}
