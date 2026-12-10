import 'dart:async';

import 'package:aegis/models/alert_model.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class AlertNotificationAction {
  const AlertNotificationAction({this.actionId, this.payload});

  final String? actionId;
  final String? payload;
}

class AlertNotificationService {
  AlertNotificationService._();

  static const int liveAlertNotificationId = 1;
  static const String endAlertActionId = 'end-alert';

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static final StreamController<AlertNotificationAction> _actions =
      StreamController<AlertNotificationAction>.broadcast();

  static AlertNotificationAction? _initialAction;

  static Stream<AlertNotificationAction> get actions => _actions.stream;

  static const AndroidNotificationChannel _highImportanceChannel =
      AndroidNotificationChannel(
        'active_alerts_channel',
        'Active Alerts',
        description: 'Used for urgent foreground and background alerts.',
        importance: Importance.max,
        playSound: true,
      );

  static Future<void> initialize() async {
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );

    final launchDetails = await _localNotifications
        .getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      final response = launchDetails?.notificationResponse;
      if (response != null) {
        _initialAction = AlertNotificationAction(
          actionId: response.actionId,
          payload: response.payload,
        );
      }
    }

    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_highImportanceChannel);

    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );

    FirebaseMessaging.onMessage.listen((message) async {
      final notification = message.notification;
      if (notification == null) return;

      await showIncomingNotification(
        id: notification.hashCode,
        title: notification.title ?? 'Alert',
        body: notification.body ?? '',
      );
    });
  }

  static AlertNotificationAction? takeInitialAction() {
    final action = _initialAction;
    _initialAction = null;
    return action;
  }

  static void _handleNotificationResponse(NotificationResponse response) {
    final action = AlertNotificationAction(
      actionId: response.actionId,
      payload: response.payload,
    );
    if (_actions.hasListener) {
      _actions.add(action);
    } else {
      _initialAction = action;
    }
  }

  static Future<void> showLiveAlert({required AlertModel alert}) async {
    await _localNotifications.show(
      liveAlertNotificationId,
      'SOS alert is active',
      'Your trusted contacts have been notified.',
      NotificationDetails(
        android: AndroidNotificationDetails(
          _highImportanceChannel.id,
          _highImportanceChannel.name,
          channelDescription: _highImportanceChannel.description,
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          ongoing: true,
          autoCancel: false,
          showWhen: true,
          when: alert.createdAt.millisecondsSinceEpoch,
          usesChronometer: true,
          actions: const [
            AndroidNotificationAction(
              endAlertActionId,
              'End Alert',
              showsUserInterface: true,
              cancelNotification: false,
            ),
          ],
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: alert.id,
    );
  }

  static Future<void> showIncomingNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    await _localNotifications.show(
      id,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _highImportanceChannel.id,
          _highImportanceChannel.name,
          channelDescription: _highImportanceChannel.description,
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          ongoing: false,
          autoCancel: true,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }

  static Future<void> cancelLiveAlert() =>
      _localNotifications.cancel(liveAlertNotificationId);
}
