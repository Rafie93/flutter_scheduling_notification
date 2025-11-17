import 'dart:async';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;
  Timer? _scheduledTimer;

  // Initialize notification service
  Future<void> initialize() async {
    if (_isInitialized) return;

    // Initialize timezone data
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
    );

    await _notifications.initialize(
      settings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Create notification channels
    await _createNotificationChannels();

    // Request permission untuk Android 13+
    await _requestPermissions();

    _isInitialized = true;
  }

  // Create notification channels for Android
  Future<void> _createNotificationChannels() async {
    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
        _notifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();

    if (androidImplementation != null) {
      // Simple channel
      await androidImplementation.createNotificationChannel(
        const AndroidNotificationChannel(
          'simple_channel',
          'Simple Notifications',
          description: 'Channel untuk notifikasi sederhana',
          importance: Importance.high,
        ),
      );

      // Scheduled channel
      await androidImplementation.createNotificationChannel(
        const AndroidNotificationChannel(
          'scheduled_channel',
          'Scheduled Notifications',
          description: 'Channel untuk notifikasi terjadwal',
          importance: Importance.high,
        ),
      );

      // Periodic channel
      await androidImplementation.createNotificationChannel(
        const AndroidNotificationChannel(
          'periodic_channel',
          'Periodic Notifications',
          description: 'Channel untuk notifikasi berkala',
          importance: Importance.high,
        ),
      );
    }
  }

  // Request notification permissions
  Future<void> _requestPermissions() async {
    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
        _notifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();

    await androidImplementation?.requestNotificationsPermission();
  }

  // Handler ketika notifikasi di-tap
  void _onNotificationTapped(NotificationResponse response) {
    // print('Notifikasi diklik: ${response.payload}');
  }

  // 1. NOTIFIKASI SEDERHANA (Instant)
  Future<void> showSimpleNotification({
    required String title,
    required String body,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'simple_channel',
          'Simple Notifications',
          channelDescription: 'Channel untuk notifikasi sederhana',
          importance: Importance.high,
          priority: Priority.high,
          showWhen: true,
        );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    await _notifications.show(
      0, // ID notifikasi
      title,
      body,
      notificationDetails,
      payload: 'simple_notification',
    );
  }

  // 2. NOTIFIKASI TERJADWAL
  Future<void> scheduleNotification({
    required String title,
    required String body,
    required Duration delay,
  }) async {
    try {
      // Ensure service is initialized
      if (!_isInitialized) {
        await initialize();
      }

      // Cancel any existing scheduled timer
      _scheduledTimer?.cancel();

      // For short delays (less than 60 seconds), use Timer/Future.delayed
      // This is more reliable than exact alarms for very short delays
      if (delay.inSeconds < 60) {
        print(
          'Scheduling notification with Timer for ${delay.inSeconds} seconds',
        );

        // Cancel notification dengan ID 1 terlebih dahulu jika ada
        await _notifications.cancel(1);

        _scheduledTimer = Timer(delay, () async {
          print('Timer fired, showing notification now');
          await _showScheduledNotification(title: title, body: body);
        });
        print('Notification timer started');
        return;
      }

      // For longer delays (>= 60 seconds), use zonedSchedule with timezone
      final scheduledTime = tz.TZDateTime.now(tz.local).add(delay);

      // Ensure scheduled time is in the future
      final now = tz.TZDateTime.now(tz.local);
      if (scheduledTime.isBefore(now) || scheduledTime.isAtSameMomentAs(now)) {
        throw Exception(
          'Scheduled time must be in the future. Current: $now, Scheduled: $scheduledTime',
        );
      }

      print(
        'Scheduling notification at: $scheduledTime (in ${delay.inSeconds} seconds)',
      );
      print('Current time: $now');

      const AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
            'scheduled_channel',
            'Scheduled Notifications',
            channelDescription: 'Channel untuk notifikasi terjadwal',
            importance: Importance.high,
            priority: Priority.high,
            enableVibration: true,
            playSound: true,
            showWhen: true,
            channelShowBadge: true,
          );

      const NotificationDetails notificationDetails = NotificationDetails(
        android: androidDetails,
      );

      // Try exactAllowWhileIdle first, then fallback to other modes
      try {
        await _notifications.zonedSchedule(
          1,
          title,
          body,
          scheduledTime,
          notificationDetails,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          payload: 'scheduled_notification',
        );
        print(
          'Notification scheduled successfully with exactAllowWhileIdle mode',
        );
      } catch (e) {
        print('Failed with exactAllowWhileIdle, trying exact: $e');
        try {
          await _notifications.zonedSchedule(
            1,
            title,
            body,
            scheduledTime,
            notificationDetails,
            androidScheduleMode: AndroidScheduleMode.exact,
            payload: 'scheduled_notification',
          );
          print('Notification scheduled successfully with exact mode');
        } catch (e2) {
          print('Failed with exact, trying inexactAllowWhileIdle: $e2');
          await _notifications.zonedSchedule(
            1,
            title,
            body,
            scheduledTime,
            notificationDetails,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: 'scheduled_notification',
          );
          print(
            'Notification scheduled successfully with inexactAllowWhileIdle mode',
          );
        }
      }
    } catch (e) {
      print('Error in scheduleNotification: $e');
      rethrow;
    }
  }

  // Helper method untuk menampilkan notifikasi terjadwal
  Future<void> _showScheduledNotification({
    required String title,
    required String body,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'scheduled_channel',
          'Scheduled Notifications',
          channelDescription: 'Channel untuk notifikasi terjadwal',
          importance: Importance.high,
          priority: Priority.high,
          enableVibration: true,
          playSound: true,
          showWhen: true,
          channelShowBadge: true,
        );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    await _notifications.show(
      1,
      title,
      body,
      notificationDetails,
      payload: 'scheduled_notification',
    );
    print('Scheduled notification displayed');
  }

  // 3. NOTIFIKASI BERKALA (Periodic)

  // Batalkan notifikasi tertentu
  Future<void> cancelNotification(int id) async {
    if (id == 1) {
      // Cancel timer untuk notifikasi terjadwal dengan delay pendek
      _scheduledTimer?.cancel();
      _scheduledTimer = null;
    }
    await _notifications.cancel(id);
  }

  // Batalkan semua notifikasi
  Future<void> cancelAllNotifications() async {
    // Cancel timer jika ada
    _scheduledTimer?.cancel();
    _scheduledTimer = null;
    await _notifications.cancelAll();
  }

  // Cleanup timer
  void dispose() {
    _scheduledTimer?.cancel();
    _scheduledTimer = null;
  }

  // Dapatkan notifikasi yang sedang aktif
  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    return await _notifications.pendingNotificationRequests();
  }
}
