import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../app/config.dart';
import '../../app/providers/core_providers.dart';
import '../../data/api/api_client.dart';
import '../../data/api/auth_interceptor.dart';
import '../../data/models/models.dart';
import '../../data/repositories/api_notification_repository.dart';
import '../../data/repositories/notification_repository.dart';
import 'local_notifier.dart';
import 'notification_permission.dart';

/// Arka plan görevinin adı. iOS'ta `Info.plist`'teki
/// `BGTaskSchedulerPermittedIdentifiers` ve `AppDelegate` ile aynı olmalı.
const backgroundCheckTask = 'tr.edu.ankara.kampusKayipEsya.bildirimKontrol';

/// En sık çalışma aralığı. Android'de en az 15 dakika; iOS'ta zamanı sistem
/// belirler (pil, kullanım alışkanlığı), bu yalnızca "daha erken değil" demek.
const backgroundCheckFrequency = Duration(minutes: 15);

/// Bir çalışmada en fazla bu kadar yerel bildirim gösterilir.
const _maxPerRun = 3;

/// Telefonda en son gösterilen (görülen) bildirim. Ön plandaki kontrol ve
/// arka plan görevi bunu paylaşır; aynı bildirim iki kez gösterilmez.
///
/// Numara yetmez: web aynı sohbetin okunmamış mesajlarını tek bildirimde
/// toplar (numara aynı, `createdAt` yeni). Bu yüzden zaman da tutulur.
class SeenNotifications {
  const SeenNotifications(this.id, this.at);

  static const idKey = 'seen_notification_id';
  static const atKey = 'seen_notification_at';

  final int id;
  final DateTime at;

  static SeenNotifications? read(SharedPreferences prefs) {
    final id = prefs.getInt(idKey);
    final at = DateTime.tryParse(prefs.getString(atKey) ?? '');
    return id == null || at == null ? null : SeenNotifications(id, at);
  }

  /// [list] görüldü: en büyük numara ve en yeni zaman saklanır (geri gitmez).
  static Future<void> markSeen(
    SharedPreferences prefs,
    List<AppNotification> list,
  ) async {
    if (list.isEmpty) return;
    final old = read(prefs);
    var id = old?.id ?? 0;
    var at = old?.at ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    for (final n in list) {
      id = max(id, n.id);
      if (n.createdAt.isAfter(at)) at = n.createdAt;
    }
    await prefs.setInt(idKey, id);
    await prefs.setString(atKey, at.toUtc().toIso8601String());
  }

  /// Daha önce telefonda gösterilmiş (ya da ilk çalışmada zaten var olan)
  /// bir bildirim mi?
  bool covers(AppNotification n) => n.id <= id && !n.createdAt.isAfter(at);
}

/// Arka plan görevinin işi: ilk sayfayı ister, daha önce görülmemiş okunmamış
/// bildirimler için yerel bildirim gösterir.
class BackgroundNotificationCheck {
  BackgroundNotificationCheck({
    required this.prefs,
    required this.repository,
    required this.notifier,
  });

  final SharedPreferences prefs;
  final NotificationRepository repository;
  final LocalNotifier notifier;

  /// Gösterilen bildirim sayısı.
  Future<int> run() async {
    final list = (await repository.getNotificationsPage(1)).items;
    final seen = SeenNotifications.read(prefs);
    await SeenNotifications.markSeen(prefs, list);
    // İlk çalışma: yalnızca başlangıç noktası; eski bildirimler gösterilmez.
    if (seen == null) return 0;
    final fresh = [
      for (final n in list)
        if (!n.isRead && !seen.covers(n)) n,
    ];
    if (fresh.isEmpty) return 0;
    await notifier.init();
    final unread = list.where((n) => !n.isRead).length;
    final shown = fresh.take(_maxPerRun).toList();
    // En eskiden yeniye; telefonda en yenisi üstte kalır.
    for (final n in shown.reversed) {
      await notifier.show(n, badge: unread);
    }
    return shown.length;
  }
}

/// Arka planda çalışan giriş noktası (uygulama kapalı ya da askıdayken).
@pragma('vm:entry-point')
void backgroundCallbackDispatcher() {
  Workmanager().executeTask((task, _) async {
    if (task != backgroundCheckTask) return true;
    try {
      WidgetsFlutterBinding.ensureInitialized();
      await _runInBackground();
    } catch (_) {
      // Ağ yoksa ya da sunucu yanıt vermezse bir sonraki çalışmada denenir.
    }
    return true;
  });
}

Future<void> _runInBackground() async {
  final prefs = await SharedPreferences.getInstance();
  // "Şimdi değil" dendiyse telefonda bildirim gösterilmez.
  if (prefs.getString(NotificationPromptNotifier.key) ==
      NotificationPrompt.later.name) {
    return;
  }
  const storage = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );
  final token = await storage.read(key: TokenKeys.jwt);
  final expires = DateTime.tryParse(
    await storage.read(key: TokenKeys.expiresAt) ?? '',
  );
  if (token == null || expires == null || expires.isBefore(DateTime.now())) {
    return; // Oturum yok: sorulacak bir şey yok.
  }
  final baseUrl =
      (kDebugMode ? prefs.getString(ApiBaseUrlNotifier.key) : null) ?? apiBase;
  final client = ApiClient(
    baseUrl: baseUrl,
    interceptors: [AuthInterceptor(storage, () {})],
  );
  try {
    await BackgroundNotificationCheck(
      prefs: prefs,
      repository: ApiNotificationRepository(client),
      notifier: PluginLocalNotifier(),
    ).run();
  } finally {
    client.dio.close();
  }
}

/// Uygulama açılırken bir kez: arka plan görevini kaydeder. Görev zaten
/// kayıtlıysa olduğu gibi kalır. Testlerde ve masaüstünde bir şey yapmaz.
Future<void> registerBackgroundCheck() async {
  if (kIsWeb || useMockData || !(Platform.isIOS || Platform.isAndroid)) {
    return;
  }
  try {
    await Workmanager().initialize(backgroundCallbackDispatcher);
    await Workmanager().registerPeriodicTask(
      backgroundCheckTask,
      backgroundCheckTask,
      frequency: backgroundCheckFrequency,
      initialDelay: backgroundCheckFrequency,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  } catch (_) {
    // Arka plan görevi kurulamazsa bildirimler yine uygulama açıkken gelir.
  }
}
