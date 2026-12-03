import '../../../core/utils/formatters.dart';
import '../data/eviction_repository.dart';
import 'contract.dart';

/// Sözleşme bitişine kaç gün kala hatırlatılır (iki tarafa).
const int contractEndReminderDays = 30;

/// Türk Borçlar Kanunu m. 347: kiracı, belirli süreli sözleşmenin
/// bitiminden en az 15 gün önce bildirimde bulunmazsa sözleşme aynı
/// koşullarla bir yıl uzar.
const int tenantNoticeDays = 15;

/// Kiracıya fesih bildirimi hatırlatması, son günden kaç gün önce.
const int tenantNoticeReminderLeadDays = 5;

/// Bildirimlerin gönderildiği saat (yerel saat).
const int reminderHour = 10;

/// Zamanlanmış (yerel) bildirim.
class ScheduledReminder {
  const ScheduledReminder({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
  });

  /// Aynı sözleşme ve tür için hep aynı olan kimlik (yeniden planlamada
  /// eskisinin üzerine yazılır).
  final int id;
  final DateTime at;
  final String title;
  final String body;
}

DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

/// Kiracının fesih bildirimi için son gün: bitişten 15 gün önce.
DateTime tenantNoticeDeadline(Contract contract) =>
    _day(contract.endDate).subtract(const Duration(days: tenantNoticeDays));

/// Sözleşmenin bitmesine kalan gün (bugün bitiyorsa 0; geçtiyse negatif).
int daysUntilEnd(Contract contract, DateTime now) =>
    _day(contract.endDate).difference(_day(now)).inDays;

/// Aktif sözleşme 30 günden az bir süre sonra mı bitiyor?
bool isEndingSoon(Contract contract, DateTime now) {
  if (contract.status != ContractStatus.active) return false;
  final int days = daysUntilEnd(contract, now);
  return days > 0 && days <= contractEndReminderDays;
}

/// Bitiş tarihi geldiği için `expired` yapılması gereken aktif sözleşme mi?
bool shouldExpire(Contract contract, DateTime now) =>
    contract.status == ContractStatus.active &&
    daysUntilEnd(contract, now) <= 0;

/// Ekranda gösterilen kısa hatırlatma metni (yoksa `null`).
String? endingSoonMessage(Contract contract, DateTime now) {
  if (!isEndingSoon(contract, now)) return null;
  final int days = daysUntilEnd(contract, now);
  return 'Sözleşme $days gün sonra bitiyor '
      '(${Formatters.date(contract.endDate)}).';
}

/// 15 gün kuralı bilgi notu (kiracı için).
String tenantNoticeRuleText(Contract contract) =>
    'Sözleşmeyi bitiş tarihinde sona erdirmek istiyorsanız en geç '
    '${Formatters.date(tenantNoticeDeadline(contract))} tarihine kadar '
    '(bitişten $tenantNoticeDays gün önce) ev sahibinize yazılı bildirimde '
    'bulunun. Bildirim yapılmazsa sözleşme aynı koşullarla bir yıl uzamış '
    'sayılır (Türk Borçlar Kanunu m. 347).';

/// Kullanıcının taraf olduğu sözleşmeler için gelecekteki yerel
/// bildirimler. Geçmişte kalanlar planlanmaz.
List<ScheduledReminder> buildReminders(
  Iterable<Contract> contracts, {
  required String userId,
  required DateTime now,
}) {
  final List<ScheduledReminder> reminders = [];
  void add(
    String contractId,
    String kind,
    DateTime day,
    String title,
    String body,
  ) {
    final DateTime at = DateTime(day.year, day.month, day.day, reminderHour);
    if (!at.isAfter(now)) return;
    reminders.add(
      ScheduledReminder(
        id: reminderId(contractId, kind),
        at: at,
        title: title,
        body: body,
      ),
    );
  }

  for (final Contract contract in contracts) {
    if (contract.status != ContractStatus.active) continue;
    final bool isLandlord = contract.landlordId == userId;
    final bool isTenant = contract.tenantId == userId && !isLandlord;
    if (!isLandlord && !isTenant) continue;
    final String address = contract.propertyAddress;

    add(
      contract.id,
      'end',
      _day(contract.endDate)
          .subtract(const Duration(days: contractEndReminderDays)),
      'Sözleşmenin bitmesine 1 ay kaldı',
      '$address — bitiş: ${Formatters.date(contract.endDate)}.'
          '${isTenant ? ' Taşınacaksanız en geç ${Formatters.date(tenantNoticeDeadline(contract))} tarihine kadar ev sahibinize bildirin.' : ''}',
    );
    if (isTenant) {
      add(
        contract.id,
        'notice',
        tenantNoticeDeadline(contract)
            .subtract(const Duration(days: tenantNoticeReminderLeadDays)),
        'Fesih bildirimi için son günler',
        'Sözleşmeyi uzatmak istemiyorsanız en geç '
            '${Formatters.date(tenantNoticeDeadline(contract))} tarihine '
            'kadar ev sahibinize bildirin; aksi halde sözleşme 1 yıl uzar.',
      );
    }
    if (isLandlord) {
      add(
        contract.id,
        'eviction',
        evictionAvailableFrom(contract),
        'Tahliye taahhütnamesi gönderilebilir',
        '$address — kiracının taşınmasının üzerinden $evictionWaitingDays '
            'gün geçti. Dilerseniz tahliye taahhütnamesi gönderebilirsiniz.',
      );
    }
  }
  return reminders;
}

/// Sözleşme kimliği ve hatırlatma türünden kararlı, pozitif 31 bit
/// bildirim kimliği (FNV-1a).
int reminderId(String contractId, String kind) {
  int hash = 0x811c9dc5;
  for (final int unit in '$contractId/$kind'.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash & 0x7FFFFFFF;
}
