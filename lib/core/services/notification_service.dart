import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../features/contracts/domain/contract_reminders.dart';

/// Yerel (cihazda zamanlanan) bildirimleri yönetir.
///
/// [sync] her çağrıldığında önceki bildirimler silinir ve verilen liste
/// yeniden planlanır; böylece biten veya değişen sözleşmenin eski
/// hatırlatması kalmaz.
abstract class ReminderNotifier {
  Future<void> sync(List<ScheduledReminder> reminders);
}

/// Bildirim desteklemeyen ortamlar (web / Chrome, testler) için: hiçbir
/// şey yapmaz. Web'de hatırlatmalar uygulama içinde kart olarak gösterilir.
class NoopReminderNotifier implements ReminderNotifier {
  const NoopReminderNotifier();

  @override
  Future<void> sync(List<ScheduledReminder> reminders) async {}
}

/// `flutter_local_notifications` ile Android ve iOS'ta çalışan bildirimler.
///
/// Saatler Türkiye saatine (Europe/Istanbul) göre planlanır. Android'de
/// "tam zamanlı alarm" izni istememek için bildirimler yaklaşık zamanlı
/// (`inexactAllowWhileIdle`) planlanır; birkaç dakikalık kayma olabilir.
class LocalReminderNotifier implements ReminderNotifier {
  LocalReminderNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  Future<bool>? _ready;

  static const String _channelId = 'contract_reminders';

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<bool> _init() async {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    // Android 13+ bildirim izni (kullanıcıya bir kez sorulur).
    final bool? granted = await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    return granted ?? true;
  }

  @override
  Future<void> sync(List<ScheduledReminder> reminders) async {
    if (!isSupported) return;
    try {
      final bool allowed = await (_ready ??= _init());
      if (!allowed) return;
      await _plugin.cancelAll();
      for (final ScheduledReminder reminder in reminders) {
        await _plugin.zonedSchedule(
          id: reminder.id,
          scheduledDate: tz.TZDateTime.from(reminder.at, tz.local),
          title: reminder.title,
          body: reminder.body,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              _channelId,
              'Sözleşme hatırlatmaları',
              channelDescription:
                  'Sözleşme bitişi, fesih bildirimi ve tahliye taahhütnamesi '
                  'hatırlatmaları',
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: DarwinNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (error) {
      // Bildirim planlanamaması uygulamayı bozmamalı; hatırlatmalar
      // uygulama içinde de gösterilir.
      debugPrint('Bildirimler planlanamadı: $error');
    }
  }
}
