import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../theme/aurora_palette.dart';

/// Schedules note reminders as local notifications (Android only; a no-op
/// in the browser preview). The notification id is the note id, so each
/// note has at most one pending reminder.
class ReminderService {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<int>.broadcast();
  bool _ready = false;

  static const _channelId = 'reminders';

  /// Note id of the notification that launched the app, if any.
  int? launchNoteId;

  /// Note ids of reminders tapped while the app is running.
  Stream<int> get taps => _taps.stream;

  bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Null until [init] has finished (and always off Android), so nothing
  /// calls into the notification plugin before it is set up.
  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _ready ? _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>() : null;

  Future<void> init() async {
    if (!isSupported) return;
    try {
      tzdata.initializeTimeZones();
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local.identifier));
    } catch (e) {
      debugPrint('Reminders: could not read the time zone, using UTC ($e)');
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_aurora'),
      ),
      onDidReceiveNotificationResponse: (r) {
        final id = int.tryParse(r.payload ?? '');
        if (id != null) _taps.add(id);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      launchNoteId = int.tryParse(launch?.notificationResponse?.payload ?? '');
    }
    _ready = true;
  }

  /// Asks for notification permission (Android 13+). True if allowed.
  Future<bool> requestPermission() async =>
      (await _android?.requestNotificationsPermission()) ?? !isSupported;

  /// Whether reminders can ring at the exact minute.
  Future<bool> canBeExact() async => (await _android?.canScheduleExactNotifications()) ?? false;

  /// Opens the system "Alarms & reminders" setting for this app.
  Future<void> requestExact() async => _android?.requestExactAlarmsPermission();

  Future<void> schedule({
    required int noteId,
    required DateTime when,
    required String title,
    required String body,
  }) async {
    if (!_ready) return;
    if (!when.isAfter(DateTime.now())) {
      await cancel(noteId);
      return;
    }
    final exact = await canBeExact();
    await _plugin.zonedSchedule(
      id: noteId,
      title: title.trim().isEmpty ? 'Reminder' : title.trim(),
      body: body,
      scheduledDate: tz.TZDateTime.from(when, tz.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Reminders',
          channelDescription: 'Note reminders from Aurora Notes',
          importance: Importance.high,
          priority: Priority.high,
          color: AuroraHues.blue,
          category: AndroidNotificationCategory.reminder,
        ),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: '$noteId',
    );
  }

  Future<void> cancel(int noteId) async {
    if (_ready) await _plugin.cancel(id: noteId);
  }
}
