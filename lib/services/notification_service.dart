import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import '../models/food.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  static FlutterLocalNotificationsPlugin? _flutterLocalNotificationsPlugin;

  factory NotificationService() => _instance;

  NotificationService._internal();

  Future<void> init() async {
    tz.initializeTimeZones();

    _flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings =
        InitializationSettings(android: initializationSettingsAndroid);

    await _flutterLocalNotificationsPlugin?.initialize(initializationSettings);
  }

  Future<void> scheduleExpiryNotification(Food food) async {
    if (food.notificationSent) return;

    final expiryDate = tz.TZDateTime.from(food.expiryDate, tz.local);
    final notificationTime = expiryDate.subtract(const Duration(days: 1));

    // Only schedule if notification time is in the future
    if (notificationTime.isBefore(tz.TZDateTime.now(tz.local))) return;

    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
          'expiry_channel',
          'Ürün Süresi Bildirimleri',
          channelDescription:
              'Ürünlerin son kullanma tarihi yaklaştığında bildirim',
          importance: Importance.max,
          priority: Priority.high,
          showWhen: false,
        );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
    );

    await _flutterLocalNotificationsPlugin?.zonedSchedule(
      food.id!,
      'Ürün Süresi Yaklaşıyor',
      '${food.name} ${food.daysUntilExpiry} gün içinde bozulabilir.',
      notificationTime,
      platformChannelSpecifics,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );

    // Mark as notification sent
    food.notificationSent = true;
  }

  Future<void> checkAndNotifyExpiringFoods(List<Food> foods) async {
    for (final food in foods) {
      if (food.isExpiringSoon && !food.notificationSent) {
        await scheduleExpiryNotification(food);
      }
    }
  }

  Future<void> cancelNotification(int foodId) async {
    await _flutterLocalNotificationsPlugin?.cancel(foodId);
  }

  Future<void> cancelAllNotifications() async {
    await _flutterLocalNotificationsPlugin?.cancelAll();
  }
}
