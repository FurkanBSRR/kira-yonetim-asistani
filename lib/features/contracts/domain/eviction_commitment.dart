import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/formatters.dart';

/// Tahliye taahhütnamesinin durumu.
///
/// Akış: ev sahibi imzalayıp talep eder (`requested`) → kiracı imzalar
/// (`signed`) veya
/// itiraz eder (`objected`) → ev sahibi tarihi düzeltip yeniden gönderir
/// (`requested`) ya da talebi iptal eder (`cancelled`). İptal edilen talebin
/// yerine yenisi açılabilir. İmzalanan taahhütname değiştirilemez.
enum EvictionStatus {
  requested('requested', 'İmza Bekliyor'),
  objected('objected', 'İtiraz Edildi'),
  signed('signed', 'İmzalandı'),
  cancelled('cancelled', 'İptal Edildi');

  const EvictionStatus(this.value, this.label);

  final String value;
  final String label;

  static EvictionStatus fromValue(String value) => values.firstWhere(
    (e) => e.value == value,
    orElse: () => throw ArgumentError('Unknown eviction status: $value'),
  );
}

/// `eviction_commitments/{contractId}` belgesinin uygulama içindeki karşılığı.
///
/// Tahliye taahhütnamesi isteğe bağlıdır: aktif bir sözleşmede ev sahibi
/// talep eder, kiracı okuyup imzalar veya itiraz eder. Belge kimliği
/// sözleşmenin kimliğidir; böylece bir sözleşmenin en fazla bir taahhüdü
/// olur ve güvenlik kuralları bağlı sözleşmeyi doğrudan okuyup tarafları
/// doğrulayabilir. Şemadaki `contractId` alanı da yazılır.
class EvictionCommitment {
  const EvictionCommitment({
    required this.contractId,
    required this.status,
    required this.evictionDate,
    required this.requestedAt,
    this.landlordSignUrl,
    this.landlordSignedAt,
    this.commitmentDate,
    this.tenantSignUrl,
    this.objection,
    this.objectedAt,
    required this.createdAt,
  });

  final String contractId;
  final EvictionStatus status;

  /// Ev sahibinin talepte belirlediği tahliye tarihi. Kiracı değiştiremez;
  /// uygun bulmazsa itiraz eder.
  final DateTime evictionDate;

  /// Talebin (yeniden) gönderildiği an.
  final DateTime requestedAt;

  /// Ev sahibinin imzası: talebi gönderirken atar. Talep düzenlenip yeniden
  /// gönderilince yeni imza alınır; böylece her sürümü iki taraf da baştan
  /// imzalar. Sıra: önce ev sahibi, sonra kiracı.
  final String? landlordSignUrl;
  final DateTime? landlordSignedAt;

  /// Taahhüdün verildiği gün: kiracının imza günü. İmzadan önce boştur.
  final DateTime? commitmentDate;

  /// Kiracı imzası (base64 `data:` adresi). İmzadan önce boştur.
  final String? tenantSignUrl;

  /// Kiracının itiraz notu ve zamanı. Talep yeniden gönderilince temizlenir.
  final String? objection;
  final DateTime? objectedAt;

  /// İlk talebin oluşturulma zamanı.
  final DateTime createdAt;

  bool get isSigned => status == EvictionStatus.signed;

  /// Kiracının yanıtını bekleyen talep.
  bool get isAwaitingTenant => status == EvictionStatus.requested;

  factory EvictionCommitment.fromMap(Map<String, dynamic> map) {
    return EvictionCommitment(
      contractId: map['contractId'] as String,
      status: EvictionStatus.fromValue(map['status'] as String),
      evictionDate: _parseDate(map['evictionDate']),
      requestedAt: _parseDate(map['requestedAt']),
      landlordSignUrl: map['landlordSignUrl'] as String?,
      landlordSignedAt: _parseOptionalDate(map['landlordSignedAt']),
      commitmentDate: _parseOptionalDate(map['commitmentDate']),
      tenantSignUrl: map['tenantSignUrl'] as String?,
      objection: map['objection'] as String?,
      objectedAt: _parseOptionalDate(map['objectedAt']),
      createdAt: _parseDate(map['createdAt']),
    );
  }

  /// Firestore'a yazılacak alanlar. Firebase deposu zaman alanlarını
  /// (`requestedAt`, `landlordSignedAt`, `commitmentDate`, `objectedAt`,
  /// `createdAt`) sunucu saatiyle yazar.
  Map<String, dynamic> toMap() {
    return {
      'contractId': contractId,
      'status': status.value,
      'evictionDate': evictionDate,
      'requestedAt': requestedAt,
      'landlordSignUrl': landlordSignUrl,
      'landlordSignedAt': landlordSignedAt,
      'commitmentDate': commitmentDate,
      'tenantSignUrl': tenantSignUrl,
      'objection': objection,
      'objectedAt': objectedAt,
      'createdAt': createdAt,
    };
  }

  /// Not: [clearObjection] itiraz notunu ve zamanını temizler.
  EvictionCommitment copyWith({
    EvictionStatus? status,
    DateTime? evictionDate,
    DateTime? requestedAt,
    String? landlordSignUrl,
    DateTime? landlordSignedAt,
    DateTime? commitmentDate,
    String? tenantSignUrl,
    String? objection,
    DateTime? objectedAt,
    bool clearObjection = false,
  }) {
    return EvictionCommitment(
      contractId: contractId,
      status: status ?? this.status,
      evictionDate: evictionDate ?? this.evictionDate,
      requestedAt: requestedAt ?? this.requestedAt,
      landlordSignUrl: landlordSignUrl ?? this.landlordSignUrl,
      landlordSignedAt: landlordSignedAt ?? this.landlordSignedAt,
      commitmentDate: commitmentDate ?? this.commitmentDate,
      tenantSignUrl: tenantSignUrl ?? this.tenantSignUrl,
      objection: clearObjection ? null : objection ?? this.objection,
      objectedAt: clearObjection ? null : objectedAt ?? this.objectedAt,
      createdAt: createdAt,
    );
  }

  /// Taahhüdün yazılı metni. Kiracının okuduğu ekranda ve PDF'te aynen
  /// kullanılır. Ev sahibinin adı bilinmiyorsa "ev sahibine" yazılır.
  static String statement({
    required String propertyAddress,
    required DateTime evictionDate,
    String? landlordName,
  }) {
    final String name = landlordName?.trim() ?? '';
    final String recipient = name.isEmpty
        ? 'ev sahibine'
        : '$name adlı ev sahibine';
    return 'Kiracısı bulunduğum $propertyAddress adresindeki taşınmazı '
        '${Formatters.date(evictionDate)} tarihinde, kiraya verildiği '
        'şekilde boşaltarak $recipient teslim edeceğimi kayıtsız şartsız '
        'kabul ve taahhüt ederim.';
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
