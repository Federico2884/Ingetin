import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'entry.dart';

abstract interface class Reminders {
  Future<bool> update(List<Entry> entries, {bool ask = false});
}

class DeviceReminders implements Reminders {
  final plugin = FlutterLocalNotificationsPlugin();
  bool ready = false;

  @override
  Future<bool> update(List<Entry> entries, {bool ask = false}) async {
    if (!ready) {
      tzdata.initializeTimeZones();
      await plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_reminder'),
        ),
      );
      ready = true;
    }
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()!;
    final now = DateTime.now();
    final pending = {
      for (final item in entries)
        for (final a in item.alerts(now)) a.id: (item, a),
    };
    final previous = await plugin.pendingNotificationRequests();
    for (final old in previous) {
      if (!pending.containsKey(old.id)) await plugin.cancel(id: old.id);
    }
    if (pending.isEmpty) return true;
    if (ask) await android.requestNotificationsPermission();
    if (await android.areNotificationsEnabled() != true) return false;
    tz.setLocalLocation(
      tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier),
    );
    for (final (item, a) in pending.values) {
      if (!a.at.isAfter(DateTime.now())) continue;
      await plugin.zonedSchedule(
        id: a.id,
        title: item.title,
        body: a.message,
        scheduledDate: tz.TZDateTime.from(a.at, tz.local),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: a.weekly
            ? DateTimeComponents.dayOfWeekAndTime
            : null,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'kuliah',
            'Pengingat kuliah',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    }
    return true;
  }
}
