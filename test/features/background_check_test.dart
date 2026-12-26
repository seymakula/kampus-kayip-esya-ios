import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/app/providers/auth_provider.dart';
import 'package:kampus_kayip_esya/app/providers/chat_providers.dart';
import 'package:kampus_kayip_esya/app/providers/core_providers.dart';
import 'package:kampus_kayip_esya/data/models/models.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_notification_repository.dart';
import 'package:kampus_kayip_esya/features/notifications/background_check.dart';
import 'package:kampus_kayip_esya/features/notifications/local_notifier.dart';
import 'package:kampus_kayip_esya/features/notifications/notifications_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_chat_service.dart';
import '../helpers/fake_local_notifier.dart';
import '../helpers/signed_in.dart';

AppNotification _n(int id, {bool read = false, int hour = 0}) =>
    AppNotification(
      id: id,
      type: NotificationType.messageReceived,
      content: 'Bildirim $id',
      linkUrl: '/claims/$id/chat',
      isRead: read,
      createdAt: DateTime.utc(2026, 12, 1, hour == 0 ? id : hour),
    );

void main() {
  late SharedPreferences prefs;
  late MockNotificationRepository repo;
  late FakeLocalNotifier local;

  BackgroundNotificationCheck check() => BackgroundNotificationCheck(
    prefs: prefs,
    repository: repo,
    notifier: local,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repo = MockNotificationRepository(
      latency: Duration.zero,
      notifications: [_n(1, read: true), _n(2)],
    );
    local = FakeLocalNotifier();
  });

  group('arka plan kontrolü', () {
    test(
      'ilk çalışma yalnızca başlangıç noktası; eskiler gösterilmez',
      () async {
        expect(await check().run(), 0);
        expect(local.shown, isEmpty);
        expect(SeenNotifications.read(prefs)!.id, 2);
      },
    );

    test('sonraki çalışmada yeni okunmamış bildirim gösterilir', () async {
      await check().run();
      repo
        ..add(_n(3))
        ..add(_n(4, read: true));

      expect(await check().run(), 1);
      expect(local.shown.single.$1.id, 3);
      // Rozet: okunmamış sayısı (2 ve 3).
      expect(local.shown.single.$2, 2);

      // Aynı bildirim ikinci kez gösterilmez.
      expect(await check().run(), 0);
    });

    test(
      'aynı sohbete yeni mesaj: numara aynı, zaman yeni → gösterilir',
      () async {
        await check().run();
        repo.replace(_n(2, hour: 20));

        expect(await check().run(), 1);
        expect(local.shown.single.$1.id, 2);
      },
    );

    test('çok sayıda birikmişse en yeni üçü', () async {
      await check().run();
      for (var i = 3; i <= 8; i++) {
        repo.add(_n(i));
      }

      expect(await check().run(), 3);
      // En eskiden yeniye: en yenisi telefonda üstte kalır.
      expect(local.shown.map((s) => s.$1.id), [6, 7, 8]);
    });
  });

  test('arka planda gösterilen, uygulama açılınca tekrar gösterilmez', () async {
    final foreground = FakeLocalNotifier();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authStateProvider.overrideWith(SignedInAuth.new),
        notificationRepositoryProvider.overrideWithValue(repo),
        localNotifierProvider.overrideWithValue(foreground),
        chatServiceProvider.overrideWithValue(FakeChatService()),
      ],
    );
    addTearDown(c.dispose);
    await c.read(notificationsProvider.future);

    // Uygulama arka plandayken 3 geldi ve görev gösterdi.
    repo.add(_n(3));
    await check().run();
    expect(local.shown.single.$1.id, 3);

    // Uygulama öne geldi: düzenli kontrol 3'ü yeniden göstermez, 4'ü gösterir.
    repo.add(_n(4));
    await c.read(notificationsProvider.notifier).poll();
    expect(foreground.shown.map((s) => s.$1.id), [4]);
  });
}
