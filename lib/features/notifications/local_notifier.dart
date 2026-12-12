import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/models.dart';
import 'notification_text.dart';

/// Telefonun bildirim kutucuğu. Testlerde sahtesi verilir.
abstract class LocalNotifier {
  Future<void> init();

  /// iOS'ta izin penceresi; Android 13+ için de aynı.
  Future<bool> requestPermission();

  /// [badge]: uygulama simgesindeki sayı (iOS).
  Future<void> show(AppNotification notification, {int? badge});

  /// Kullanıcı bir bildirime dokununca web bağlantısı (`linkUrl`).
  Stream<String> get taps;
}

class PluginLocalNotifier implements LocalNotifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<String>.broadcast();
  bool _ready = false;

  static const _android = AndroidNotificationDetails(
    'kampus_bildirimler',
    'Bildirimler',
    channelDescription: 'Talepler, ilanlar ve mesajlar',
    importance: Importance.high,
    priority: Priority.high,
  );

  @override
  Future<void> init() async {
    if (_ready) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // İzin açılışta değil, giriş yapınca istenir.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) => _tap(response.payload),
      );
      _ready = true;
      // Uygulama kapalıyken bildirime dokunularak açıldıysa.
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _tap(launch!.notificationResponse?.payload);
      }
    } catch (_) {
      // Eklentinin olmadığı ortam (testler): bildirim gösterilmez.
    }
  }

  void _tap(String? payload) {
    if (payload != null && payload.isNotEmpty) _taps.add(payload);
  }

  @override
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    try {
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
      return await android?.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> show(AppNotification notification, {int? badge}) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        id: notification.id,
        title: notification.type.title,
        body: notification.content,
        notificationDetails: NotificationDetails(
          android: _android,
          iOS: DarwinNotificationDetails(badgeNumber: badge),
        ),
        payload: notification.linkUrl ?? '',
      );
    } catch (_) {}
  }

  @override
  Stream<String> get taps => _taps.stream;
}

final localNotifierProvider = Provider<LocalNotifier>(
  (ref) => PluginLocalNotifier(),
);
