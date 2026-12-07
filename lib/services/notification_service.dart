import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../core/app_logger.dart';
import 'daily_horoscope.dart';
import 'firestore_service.dart';
import 'notification_deep_link.dart';
import 'notification_schedule.dart';

/// Push & local notifications for Dharm Guru Shrinkhala.
///
/// - Schedules daily horoscope notifications locally on the device using
///   [DailyHoroscopeEngine] so users receive daily alerts automatically
///   without waiting for the admin panel.
/// - Handles both local notification taps and FCM push notification taps
///   via [onDeepLink] so tapping a horoscope notification opens
///   [HoroscopeScreen] directly inside the app.
class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  static bool _localInitialized = false;
  static bool _tzInitialized = false;
  static void Function(NotificationDeepLink link)? _deepLinkHandler;

  static const int _dailyHoroscopeNotifId = 1001;
  static const String _channelId = 'dharm_guru_horoscope';
  static const String _channelName = 'Daily Horoscope';
  static const String _channelDesc =
      'Daily Vedic horoscope & Panchang reminders';
  static const String _bookingsChannelId = 'dharm_guru_bookings';
  static const String _bookingsChannelName = 'Bookings';
  static const String _bookingsChannelDesc =
      'Consultation booking reminders and confirmations';

  /// Stable notification id for one booking. Dart string
  /// hash codes are not stable across runs, so this folds
  /// the code units instead; the same booking id always
  /// maps to the same notification id, so rescheduling
  /// replaces the old reminder instead of doubling it.
  static int _bookingNotifId(String bookingId) {
    int hash = 0;
    for (final int unit in bookingId.codeUnits) {
      hash = (hash * 31 + unit) % 1000000;
    }
    return 2000 + hash;
  }

  static bool get _isTestEnv =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  static Future<void> _ensureLocalInitialized() async {
    if (_isTestEnv || kIsWeb) return;
    if (!_tzInitialized) {
      try {
        tz_data.initializeTimeZones();
        tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      } catch (_) {}
      _tzInitialized = true;
    }
    if (_localInitialized) return;
    const AndroidInitializationSettings androidInit =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initSettings = InitializationSettings(
      android: androidInit,
    );
    await _local.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final String? payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          _dispatchPayload(payload);
        }
      },
    );
    final NotificationAppLaunchDetails? launch =
        await _local.getNotificationAppLaunchDetails();
    if (launch != null &&
        launch.didNotificationLaunchApp &&
        (launch.notificationResponse?.payload?.isNotEmpty ?? false)) {
      _dispatchPayload(launch.notificationResponse!.payload!);
    }
    _localInitialized = true;
  }

  static void _dispatchPayload(String payload) {
    final NotificationDeepLink link = NotificationDeepLink.parse(
      <String, String>{'target': payload},
    );
    _deepLinkHandler?.call(link);
  }

  /// Registers the deep-link handler used when a user taps a notification.
  static void setDeepLinkHandler(
    void Function(NotificationDeepLink link)? handler,
  ) {
    _deepLinkHandler = handler;
  }

  /// Fetches the FCM token, stores it for the signed in user when authorised,
  /// initializes local notifications, and wires notification tap deep-links.
  static Future<void> initialise({
    String? uid,
    FirestoreService? firestore,
    void Function(NotificationDeepLink link)? onDeepLink,
  }) async {
    if (onDeepLink != null) {
      _deepLinkHandler = onDeepLink;
    }
    try {
      await _ensureLocalInitialized();
    } catch (error) {
      if (kDebugMode) {
        AppLogger.error('Local notification init failed', error);
      }
    }
    if (_isTestEnv) return;
    final FirebaseMessaging messaging = FirebaseMessaging.instance;
    try {
      final String? token = await messaging.getToken();
      if (uid != null &&
          token != null &&
          await _authorised(messaging)) {
        await storeToken(uid: uid, token: token, firestore: firestore);
      }
    } catch (error) {
      if (kDebugMode) {
        AppLogger.error('FCM token fetch failed', error);
      }
    }
    messaging.onTokenRefresh.listen((String newToken) async {
      if (uid == null) return;
      try {
        if (!await _authorised(messaging)) return;
        await storeToken(uid: uid, token: newToken, firestore: firestore);
      } catch (error) {
        if (kDebugMode) {
          AppLogger.error('FCM token refresh store failed', error);
        }
      }
    });
    try {
      final RemoteMessage? initial = await messaging.getInitialMessage();
      if (initial != null) {
        final Map<String, String> data = initial.data.map(
          (String k, dynamic v) => MapEntry<String, String>(k, v.toString()),
        );
        _deepLinkHandler?.call(NotificationDeepLink.parse(data));
      }
    } catch (_) {}
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      final Map<String, String> data = message.data.map(
        (String k, dynamic v) => MapEntry<String, String>(k, v.toString()),
      );
      _deepLinkHandler?.call(NotificationDeepLink.parse(data));
    });
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (kDebugMode) {
        debugPrint('FCM message received: ${message.messageId}');
      }
    });
  }

  /// Schedules a recurring daily horoscope local notification at [timeHHmm]
  /// (default 06:00). Tapping it opens Daily Horoscope inside the app.
  static Future<void> scheduleDailyHoroscope({
    required String rashi,
    String timeHHmm = '06:00',
  }) async {
    if (_isTestEnv || kIsWeb) return;
    try {
      await _ensureLocalInitialized();
      final DateTime now = DateTime.now();
      final DateTime next = NotificationSchedule.nextDailyAlertAfter(
        now,
        timeHHmm,
      );
      final DailyHoroscopeReading reading = DailyHoroscopeEngine.forRashi(
        rashi: rashi,
        asOf: next,
      );
      final tz.TZDateTime scheduled = tz.TZDateTime.from(next, tz.local);
      const NotificationDetails details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      );
      await _local.zonedSchedule(
        id: _dailyHoroscopeNotifId,
        title: 'Daily Horoscope • ${reading.rashi}',
        body: reading.summary,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'horoscope',
      );
    } catch (error) {
      if (kDebugMode) {
        AppLogger.error('Daily horoscope schedule failed', error);
      }
    }
  }

  /// Sends an immediate daily horoscope notification so the user can see
  /// today's alert right away and tap it to open Horoscope inside the app.
  static Future<void> showDailyHoroscopeNow({required String rashi}) async {
    if (_isTestEnv || kIsWeb) return;
    try {
      await _ensureLocalInitialized();
      final DailyHoroscopeReading reading = DailyHoroscopeEngine.forRashi(
        rashi: rashi,
      );
      const NotificationDetails details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      await _local.show(
        id: _dailyHoroscopeNotifId + 1,
        title: 'Today\'s Horoscope • ${reading.rashi}',
        body: reading.summary,
        notificationDetails: details,
        payload: 'horoscope',
      );
    } catch (error) {
      if (kDebugMode) {
        AppLogger.error('Immediate horoscope notification failed', error);
      }
    }
  }

  static Future<void> cancelDailyHoroscope() async {
    if (_isTestEnv || kIsWeb) return;
    try {
      await _local.cancel(id: _dailyHoroscopeNotifId);
    } catch (_) {}
  }

  /// Schedules the booking day reminder for one booking:
  /// a local notification at 08:00 on the booking day
  /// saying the booking is today. Tapping it opens My
  /// Bookings on that booking. No-op when the date or
  /// time is unparseable or that morning already passed.
  /// Safe to call again for the same booking: the same
  /// notification id replaces the old reminder.
  static Future<void> scheduleBookingDayReminder({
    required String bookingId,
    required String date,
    required String time,
  }) async {
    if (_isTestEnv || kIsWeb) return;
    if (bookingId.isEmpty) return;
    try {
      final DateTime? at =
          NotificationSchedule.bookingDayReminderTime(
        date: date,
        time: time,
        now: DateTime.now(),
      );
      if (at == null) return;
      await _ensureLocalInitialized();
      const NotificationDetails details = NotificationDetails(
        android: AndroidNotificationDetails(
          _bookingsChannelId,
          _bookingsChannelName,
          channelDescription: _bookingsChannelDesc,
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      await _local.zonedSchedule(
        id: _bookingNotifId(bookingId),
        title: 'Your booking is today',
        body: 'Your consultation with Hans Ojha is today at $time.',
        scheduledDate: tz.TZDateTime.from(at, tz.local),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'booking:$bookingId',
      );
    } catch (error) {
      if (kDebugMode) {
        AppLogger.error('Booking day reminder schedule failed', error);
      }
    }
  }

  /// Cancels the booking day reminder for one booking, so
  /// a cancelled booking never reminds the user.
  static Future<void> cancelBookingDayReminder({
    required String bookingId,
  }) async {
    if (_isTestEnv || kIsWeb) return;
    if (bookingId.isEmpty) return;
    try {
      await _local.cancel(id: _bookingNotifId(bookingId));
    } catch (_) {}
  }

  /// Immediate local notification that a booking was
  /// confirmed. Tapping it opens My Bookings on that
  /// booking. Local only: it fires on the device that
  /// calls it, so the caller is the app watching the
  /// booking turn confirmed, not the admin device.
  static Future<void> showBookingConfirmedNow({
    required String bookingId,
    required String date,
    required String time,
  }) async {
    if (_isTestEnv || kIsWeb) return;
    if (bookingId.isEmpty) return;
    try {
      await _ensureLocalInitialized();
      const NotificationDetails details = NotificationDetails(
        android: AndroidNotificationDetails(
          _bookingsChannelId,
          _bookingsChannelName,
          channelDescription: _bookingsChannelDesc,
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      await _local.show(
        // Fixed id, below the reminder range: an immediate
        // alert never replaces a scheduled day reminder.
        id: 1999,
        title: 'Booking confirmed',
        body: 'Your consultation on $date at $time is confirmed.',
        notificationDetails: details,
        payload: 'booking:$bookingId',
      );
    } catch (error) {
      if (kDebugMode) {
        AppLogger.error('Booking confirmed notification failed', error);
      }
    }
  }

  /// True when notifications are authorised on this device.
  static Future<bool> _authorised(FirebaseMessaging messaging) async {
    final NotificationSettings settings =
        await messaging.getNotificationSettings();
    return settings.authorizationStatus ==
            AuthorizationStatus.authorized ||
        settings.authorizationStatus ==
            AuthorizationStatus.provisional;
  }

  /// Stores one token on the user document. Empty uid or
  /// empty token stores nothing.
  static Future<void> storeToken({
    required String uid,
    required String token,
    FirestoreService? firestore,
  }) async {
    if (uid.isEmpty || token.isEmpty) return;
    final FirestoreService service = firestore ?? FirestoreService();
    await service.saveUserProfile(
      uid: uid,
      data: <String, Object?>{
        'fcmTokens': FieldValue.arrayUnion(<String>[token]),
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      },
    );
  }

  /// Removes one token from the user document, for sign out.
  /// Empty uid or empty token removes nothing.
  static Future<void> removeToken({
    required String uid,
    required String token,
    FirestoreService? firestore,
  }) async {
    if (uid.isEmpty || token.isEmpty) return;
    final FirestoreService service = firestore ?? FirestoreService();
    await service.saveUserProfile(
      uid: uid,
      data: <String, Object?>{
        'fcmTokens': FieldValue.arrayRemove(<String>[token]),
      },
    );
  }
}
