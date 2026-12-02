import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../list/day_list.dart';
import '../list/uk_time.dart';
import 'alerts.dart';

/// The id of Done on what's next.
const doneAction = 'done';

/// Gets the list's reminders onto the phone, so they fire offline and with
/// the app closed.
abstract interface class Escalation {
  /// Asks for notifications, exact alarms and showing over the lock.
  Future<void> requestPermissions();

  /// Replaces whatever was scheduled with a reminder for every item of
  /// [today] still to come, and puts up what's next with a Done. [now] is
  /// the app's clock, and [skew] is how far the test panel has moved it
  /// ahead of the phone's: each reminder fires that much sooner in real
  /// time.
  Future<void> schedule(
    Today today, {
    required DateTime now,
    Duration skew = Duration.zero,
  });

  /// Nothing more fires.
  Future<void> cancelAll();

  /// Shows [alert] straight away, for testing how it arrives.
  Future<void> fireNow(PlannedAlert alert);

  /// How many reminders the phone is holding for the app.
  Future<int> pendingCount();

  /// Taps on a reminder while the app is running.
  Stream<AlertPayload> get taps;
}

/// [Escalation] with `flutter_local_notifications`: exact alarms on Android,
/// with the app's own screen over the lock for the ones that take over, and
/// the time sensitive level on iOS.
class LocalEscalation implements Escalation {
  LocalEscalation({FlutterLocalNotificationsPlugin? plugin, this.onDone})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// Runs in its own isolate when Done is pressed on what's next, without
  /// opening the app or unlocking the phone. A top level function.
  final DidReceiveBackgroundNotificationResponseCallback? onDone;

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<AlertPayload>.broadcast();
  Future<void>? _ready;

  Future<void> init() => _ready ??= _init();

  Future<void> _init() async {
    initUkTime();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = AlertPayload.parse(response.payload);
        if (payload == null) return;
        final id = response.id;
        if (id != null && id != nextUpId) unawaited(_plugin.cancel(id: id));
        _taps.add(payload);
      },
      onDidReceiveBackgroundNotificationResponse: onDone,
    );
  }

  @override
  Stream<AlertPayload> get taps => _taps.stream;

  @override
  Future<void> requestPermissions() async {
    await init();
    final android = _android;
    if (android != null) {
      await android.requestNotificationsPermission();
      await android.requestExactAlarmsPermission();
      await android.requestFullScreenIntentPermission();
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    await ios?.requestPermissions(alert: true, sound: true, badge: true);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> schedule(
    Today today, {
    required DateTime now,
    Duration skew = Duration.zero,
  }) async {
    await init();
    await _plugin.cancelAll();
    for (final alert in alertsFor(today, now)) {
      await _schedule(alert, alert.at.subtract(skew));
    }
    final next = nextUpFor(today, now);
    if (next != null && _android != null) {
      await _plugin.show(
        id: next.id,
        title: next.title,
        body: next.body,
        notificationDetails: _nextUp,
        payload: next.payload.encode(),
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    await init();
    await _plugin.cancelAll();
  }

  @override
  Future<void> fireNow(PlannedAlert alert) async {
    await init();
    await _plugin.show(
      id: alert.id,
      title: alert.title,
      body: alert.body,
      notificationDetails: _details(alert),
      payload: alert.payload.encode(),
    );
  }

  @override
  Future<int> pendingCount() async {
    await init();
    return (await _plugin.pendingNotificationRequests()).length;
  }

  static NotificationDetails _details(PlannedAlert alert) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          'day23_reminders',
          'Reminders',
          channelDescription: "Each thing on today's list, at its time",
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          fullScreenIntent: alert.fullScreen,
        ),
        iOS: const DarwinNotificationDetails(
          interruptionLevel: InterruptionLevel.timeSensitive,
          presentAlert: true,
          presentSound: true,
        ),
      );

  /// Quiet and always there, in the alarm category so Do Not Disturb
  /// doesn't hide it, and public so it reads in full on the lock screen.
  static const _nextUp = NotificationDetails(
    android: AndroidNotificationDetails(
      'day23_next',
      "What's next",
      channelDescription: "The next thing on today's list, with Done",
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
      playSound: false,
      enableVibration: false,
      onlyAlertOnce: true,
      ongoing: true,
      autoCancel: false,
      actions: [AndroidNotificationAction(doneAction, 'Done')],
    ),
  );

  Future<void> _schedule(PlannedAlert alert, DateTime at) async {
    Future<void> book(AndroidScheduleMode mode) => _plugin.zonedSchedule(
      id: alert.id,
      scheduledDate: tz.TZDateTime.from(at, london),
      notificationDetails: _details(alert),
      androidScheduleMode: mode,
      title: alert.title,
      body: alert.body,
      payload: alert.payload.encode(),
    );
    try {
      await book(AndroidScheduleMode.alarmClock);
    } on PlatformException catch (e) {
      // Exact alarms refused: fall back to inexact rather than nothing.
      debugPrint('Exact alarm refused (${e.code}), scheduling inexact');
      await book(AndroidScheduleMode.inexactAllowWhileIdle);
    }
  }
}
