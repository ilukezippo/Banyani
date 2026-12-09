import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/money.dart';
import '../domain/reminders.dart';

abstract class ReminderService {
  /// Replaces every scheduled reminder with [reminders].
  Future<void> sync(List<Reminder> reminders, {required String lang});
  Future<bool> requestPermission();
}

class NoopReminderService implements ReminderService {
  @override
  Future<void> sync(List<Reminder> reminders, {required String lang}) async {}
  @override
  Future<bool> requestPermission() async => false;
}

/// Android local notifications (inexact, so no exact-alarm permission needed).
class LocalReminderService implements ReminderService {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  Future<void> _init() async {
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Kuwait'));
    }
    await _plugin.initialize(
        settings: const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher')));
  }

  static const _maxScheduled = 50;

  @override
  Future<void> sync(List<Reminder> reminders, {required String lang}) async {
    await (_ready ??= _init());
    await _plugin.cancelAllPendingNotifications();
    final ar = lang != 'en';
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'payments',
        ar ? 'الدفعات القادمة' : 'Upcoming payments',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    final sorted = [...reminders]..sort((a, b) => a.at.compareTo(b.at));
    for (final r in sorted.take(_maxScheduled)) {
      final amount = formatFils(r.remainingFils, locale: lang);
      await _plugin.zonedSchedule(
        id: r.id,
        scheduledDate: tz.TZDateTime.from(r.at, tz.local),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: ar ? 'دفعة قادمة: ${r.companyName}' : 'Payment due: ${r.companyName}',
        body: ar
            ? '${r.label} — ${r.daysBefore == 0 ? 'مستحقة اليوم' : 'مستحقة بعد ${r.daysBefore} أيام'}، والمتبقي $amount'
            : '${r.label} — ${r.daysBefore == 0 ? 'due today' : 'due in ${r.daysBefore} days'}, remaining $amount',
      );
    }
  }

  @override
  Future<bool> requestPermission() async {
    await (_ready ??= _init());
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? false;
  }
}

final reminderServiceProvider = Provider<ReminderService>(
    (ref) => kIsWeb ? NoopReminderService() : LocalReminderService());
