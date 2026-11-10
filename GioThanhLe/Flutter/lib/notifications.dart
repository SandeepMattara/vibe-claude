import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';
import 'my_churches.dart';

/// Thông báo hẹn giờ trên máy: nhắc trước giờ lễ (lặp hằng tuần) và
/// Lời Chúa mỗi sáng (lặp hằng ngày). Không dùng server.
class Notifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static final navigatorKey = GlobalKey<NavigatorState>();

  /// Mở màn tương ứng khi bấm thông báo ('loichua' hoặc `parish:<url>`).
  static void Function(String payload)? onOpen;

  static const _dailyId = 1;
  // iOS chỉ giữ tối đa 64 thông báo chờ -> chừa chỗ cho thông báo hằng ngày.
  static const _maxMass = 60;

  static const _massChannel = AndroidNotificationDetails(
    'mass_reminder',
    'Nhắc giờ lễ',
    channelDescription: 'Nhắc trước giờ lễ ở nhà thờ bạn chọn',
    importance: Importance.high,
    priority: Priority.high,
  );
  static const _dailyChannel = AndroidNotificationDetails(
    'daily_word',
    'Lời Chúa mỗi ngày',
    channelDescription: 'Câu Lời Chúa mỗi sáng',
  );

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    // Giờ lễ là giờ Việt Nam, kể cả khi máy đặt múi giờ khác.
    tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload != null) onOpen?.call(r.payload!);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final payload = launch?.notificationResponse?.payload;
    if (launch?.didNotificationLaunchApp == true && payload != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => onOpen?.call(payload),
      );
    }
  }

  /// Xin quyền thông báo; false nếu người dùng từ chối.
  static Future<bool> requestPermission() async {
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? true;
  }

  // ---- Lời Chúa mỗi sáng ----

  static Future<(bool, TimeOfDay)> dailySetting() async {
    final p = await SharedPreferences.getInstance();
    return (
      p.getBool('daily:on') ?? false,
      TimeOfDay(
        hour: p.getInt('daily:h') ?? 6,
        minute: p.getInt('daily:m') ?? 0,
      ),
    );
  }

  static Future<void> setDaily(bool on, TimeOfDay t) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('daily:on', on);
    await p.setInt('daily:h', t.hour);
    await p.setInt('daily:m', t.minute);
    await rescheduleAll();
  }

  /// Gọi khi tải được bài hôm nay để thông báo sáng mai có câu Lời Chúa mới.
  static Future<void> setLatestVerse(String verse) async {
    final p = await SharedPreferences.getInstance();
    final v = verse.replaceAll('\n', ' ').trim();
    if (v.isEmpty || p.getString('daily:verse') == v) return;
    await p.setString('daily:verse', v);
    if (p.getBool('daily:on') ?? false) await rescheduleAll();
  }

  // ---- Lập lịch lại toàn bộ ----

  static Future<void> rescheduleAll() async {
    await _plugin.cancelAll();
    final prefs = await SharedPreferences.getInstance();

    final (dailyOn, t) = await dailySetting();
    if (dailyOn) {
      final verse = prefs.getString('daily:verse');
      await _plugin.zonedSchedule(
        id: _dailyId,
        title: 'Lời Chúa hôm nay',
        body: verse ?? 'Mở để đọc Bài đọc, Tin Mừng và suy niệm hôm nay.',
        scheduledDate: _next(
          DateTime.now().weekday,
          t.hour,
          t.minute,
          daily: true,
        ),
        notificationDetails: const NotificationDetails(
          android: _dailyChannel,
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'loichua',
      );
    }

    final reminders = MyChurches.instance.reminders;
    if (reminders.isEmpty) return;
    var id = 100;
    for (final (p, _) in await MyChurches.instance.resolve()) {
      final before = reminders[p.url];
      if (before == null) continue;
      for (var d = 0; d < 7; d++) {
        for (final time in p.massTimes[d]) {
          final hm = time.split(':');
          if (hm.length != 2) continue;
          final mass = DateTime(2000, 1, 1, int.parse(hm[0]), int.parse(hm[1]));
          final at = mass.subtract(Duration(minutes: before));
          // dayKeys: 0 = Chúa Nhật -> DateTime.weekday 7; lùi ngày nếu qua nửa đêm.
          var weekday = d == 0 ? 7 : d;
          if (at.day != mass.day) weekday = weekday == 1 ? 7 : weekday - 1;
          if (id - 100 >= _maxMass) return;
          await _plugin.zonedSchedule(
            id: id++,
            title: 'Sắp đến giờ lễ $time',
            body: '${p.title} · còn $before phút',
            scheduledDate: _next(weekday, at.hour, at.minute),
            notificationDetails: const NotificationDetails(
              android: _massChannel,
              iOS: DarwinNotificationDetails(),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
            payload: 'parish:${p.url}',
          );
        }
      }
    }
  }

  /// Lần tới (trong tương lai) rơi vào [weekday] lúc [h]:[m] giờ Việt Nam.
  static tz.TZDateTime _next(int weekday, int h, int m, {bool daily = false}) {
    final now = tz.TZDateTime.now(tz.local);
    var t = tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);
    if (daily) return t.isAfter(now) ? t : t.add(const Duration(days: 1));
    while (t.weekday != weekday || !t.isAfter(now)) {
      t = t.add(const Duration(days: 1));
    }
    return t;
  }

  /// Số buổi lễ được nhắc mỗi tuần (để báo khi vượt giới hạn iOS).
  static int countMass(Iterable<Parish> parishes) => parishes.fold(
    0,
    (n, p) => n + p.massTimes.fold(0, (a, d) => a + d.length),
  );
}
