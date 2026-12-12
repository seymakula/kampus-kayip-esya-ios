import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/app/app.dart';
import 'package:kampus_kayip_esya/app/providers/auth_provider.dart';
import 'package:kampus_kayip_esya/app/providers/chat_providers.dart';
import 'package:kampus_kayip_esya/app/providers/core_providers.dart';
import 'package:kampus_kayip_esya/data/mock/mock_data.dart';
import 'package:kampus_kayip_esya/data/models/models.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_claim_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_item_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_notification_repository.dart';
import 'package:kampus_kayip_esya/features/claims/claims_screen.dart';
import 'package:kampus_kayip_esya/features/notifications/local_notifier.dart';
import 'package:kampus_kayip_esya/features/notifications/notification_text.dart';
import 'package:kampus_kayip_esya/features/notifications/notifications_provider.dart';
import 'package:kampus_kayip_esya/features/notifications/notifications_screen.dart';
import 'package:kampus_kayip_esya/features/onboarding/onboarding_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_chat_service.dart';
import '../helpers/fake_local_notifier.dart';

AppNotification _n(
  int id, {
  NotificationType type = NotificationType.claimReceived,
  String link = '/gelen-talepler',
  bool read = false,
}) => AppNotification(
  id: id,
  type: type,
  content: 'Bildirim $id',
  linkUrl: link,
  isRead: read,
  createdAt: DateTime.utc(2026, 12, 1).add(Duration(hours: id)),
);

/// Giriş yapmış kullanıcı (oturum geri yükleme akışı olmadan).
class _SignedIn extends AuthNotifier {
  @override
  AuthState build() => const AuthState.signedIn(mockCurrentUser);
}

class _SignedOut extends AuthNotifier {
  @override
  AuthState build() => const AuthState.signedOut();
}

(
  ProviderContainer,
  MockNotificationRepository,
  FakeLocalNotifier,
  FakeChatService,
)
_container({List<AppNotification>? start, bool signedIn = true}) {
  final repo = MockNotificationRepository(
    latency: Duration.zero,
    notifications: start ?? [_n(1, read: true), _n(2)],
  );
  final local = FakeLocalNotifier();
  final chat = FakeChatService();
  final c = ProviderContainer(
    overrides: [
      chatServiceProvider.overrideWithValue(chat),
      authStateProvider.overrideWith(signedIn ? _SignedIn.new : _SignedOut.new),
      notificationRepositoryProvider.overrideWithValue(repo),
      localNotifierProvider.overrideWithValue(local),
    ],
  );
  addTearDown(c.dispose);
  return (c, repo, local, chat);
}

/// Okunmamış işareti (erişilebilirlik etiketi "Okunmadı").
final _unreadDot = find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == 'Okunmadı',
);

void main() {
  group('yeni bildirim algılama', () {
    test('ilk yüklemede eski bildirimler için yerel bildirim yok', () async {
      final (c, _, local, _) = _container();

      final list = await c.read(notificationsProvider.future);

      expect(list, hasLength(2));
      expect(c.read(unreadNotificationCountProvider), 1);
      expect(local.shown, isEmpty);
    });

    test(
      'kontrolde yeni okunmamış bildirim → yerel bildirim ve rozet',
      () async {
        final (c, repo, local, _) = _container();
        await c.read(notificationsProvider.future);

        repo.add(
          _n(3, type: NotificationType.claimApproved, link: '/taleplerim'),
        );
        await c.read(notificationsProvider.notifier).poll();

        expect(local.shown, hasLength(1));
        final (shown, badge) = local.shown.single;
        expect(shown.id, 3);
        expect(shown.type.title, 'Talebin onaylandı');
        expect(badge, 2); // okunmamış: 2 ve 3
        expect(c.read(unreadNotificationCountProvider), 2);
      },
    );

    test(
      'yeni ama okunmuş gelen, ya da tekrar kontrol: yeniden bildirim yok',
      () async {
        final (c, repo, local, _) = _container();
        await c.read(notificationsProvider.future);

        repo.add(_n(3, read: true));
        await c.read(notificationsProvider.notifier).poll();
        repo.add(_n(4));
        await c.read(notificationsProvider.notifier).poll();
        await c.read(notificationsProvider.notifier).poll();

        expect(local.shown.map((s) => s.$1.id), [4]);
      },
    );

    test('bir kontrolde en fazla 3 yerel bildirim, en yeniler', () async {
      final (c, repo, local, _) = _container(start: []);
      await c.read(notificationsProvider.future);

      for (var i = 1; i <= 5; i++) {
        repo.add(_n(i));
      }
      await c.read(notificationsProvider.notifier).poll();

      expect(local.shown.map((s) => s.$1.id), [3, 4, 5]);
    });

    test(
      'SignalR ile gelen (receive): eklenir, bildirilir, tekrarı yok sayılır',
      () async {
        final (c, _, local, _) = _container();
        await c.read(notificationsProvider.future);
        final notifier = c.read(notificationsProvider.notifier);

        await notifier.receive(_n(10, type: NotificationType.messageReceived));
        await notifier.receive(_n(10, type: NotificationType.messageReceived));

        expect(c.read(notificationsProvider).value!.first.id, 10);
        expect(local.shown.map((s) => s.$1.id), [10]);
      },
    );

    // Sunucu okunmamış mesaj bildirimini aynı numarayla günceller.
    AppNotification message(String text, int minute) => AppNotification(
      id: 10,
      type: NotificationType.messageReceived,
      content: text,
      linkUrl: '/claims/2/chat',
      createdAt: DateTime.utc(2026, 12, 12, 9, minute),
    );

    test(
      'aynı sohbetin ikinci mesajı (aynı numara, SignalR): metin güncellenir, '
      'yeniden bildirilir, rozet artmaz',
      () async {
        final (c, _, local, _) = _container();
        await c.read(notificationsProvider.future);
        final notifier = c.read(notificationsProvider.notifier);

        await notifier.receive(message('Merhaba', 1));
        await notifier.receive(message('Orada mısın?', 2));

        final list = c.read(notificationsProvider).value!;
        expect(list.where((n) => n.id == 10), hasLength(1));
        expect(list.first.content, 'Orada mısın?');
        expect(local.shown.map((s) => s.$1.content), [
          'Merhaba',
          'Orada mısın?',
        ]);
        expect(c.read(unreadNotificationCountProvider), 2);
      },
    );

    test(
      'aynı sohbetin ikinci mesajı düzenli kontrolde de bildirilir',
      () async {
        final (c, repo, local, _) = _container(start: [message('Merhaba', 1)]);
        await c.read(notificationsProvider.future);

        repo.replace(message('Orada mısın?', 2));
        await c.read(notificationsProvider.notifier).poll();
        await c.read(notificationsProvider.notifier).poll();

        expect(local.shown.map((s) => s.$1.content), ['Orada mısın?']);
      },
    );

    test('giriş yapılmamışsa boş liste, istek yok', () async {
      final (c, repo, _, _) = _container(signedIn: false);
      repo.add(_n(5));

      expect(await c.read(notificationsProvider.future), isEmpty);
      await c.read(notificationsProvider.notifier).poll();
      expect(c.read(notificationsProvider).value, isEmpty);
    });
  });

  group('okundu', () {
    test('tek bildirim ve tümü; sunucuya da kaydedilir', () async {
      final (c, repo, _, _) = _container(start: [_n(1), _n(2), _n(3)]);
      final list = await c.read(notificationsProvider.future);
      final notifier = c.read(notificationsProvider.notifier);

      await notifier.markRead(list.first);
      expect(c.read(unreadNotificationCountProvider), 2);
      expect(
        (await repo.getNotifications())
            .firstWhere((n) => n.id == list.first.id)
            .isRead,
        isTrue,
      );

      await notifier.markAllRead();
      expect(c.read(unreadNotificationCountProvider), 0);
      expect((await repo.getNotifications()).every((n) => n.isRead), isTrue);
    });
  });

  group('ekranlar (uygulama, giriş yapılmış)', () {
    Future<(MockNotificationRepository, FakeLocalNotifier, FakeChatService)>
    pumpApp(WidgetTester tester, {List<AppNotification>? start}) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({'onboarding_seen': true});
      FlutterSecureStorage.setMockInitialValues({
        'jwt': 'kayitli',
        'expiresAt': '2099-01-01T00:00:00.000Z',
      });
      final prefs = OnboardingPrefs(await SharedPreferences.getInstance());
      final repo = MockNotificationRepository(
        latency: Duration.zero,
        notifications:
            start ??
            [
              _n(
                1,
                type: NotificationType.itemApproved,
                link: '/items/5',
                read: true,
              ),
              _n(
                2,
                type: NotificationType.messageReceived,
                link: '/claims/2/chat',
              ),
              _n(3),
            ],
      );
      final local = FakeLocalNotifier();
      final chat = FakeChatService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
            itemRepositoryProvider.overrideWithValue(
              MockItemRepository(latency: Duration.zero),
            ),
            claimRepositoryProvider.overrideWithValue(
              MockClaimRepository(latency: Duration.zero),
            ),
            notificationRepositoryProvider.overrideWithValue(repo),
            localNotifierProvider.overrideWithValue(local),
            chatServiceProvider.overrideWithValue(chat),
          ],
          retry: (_, _) => null,
          child: KampusKayipEsyaApp(onboardingPrefs: prefs),
        ),
      );
      await tester.pumpAndSettle();
      return (repo, local, chat);
    }

    // Ana sayfada filtre düğmesinin de rozeti var; yalnızca zilinki.
    Finder bellBadge() => find.ancestor(
      of: find.byIcon(Icons.notifications_outlined),
      matching: find.byType(Badge),
    );

    testWidgets(
      'zil rozeti okunmamış sayısını gösterir; giriş yapınca izin istenir',
      (tester) async {
        final (_, local, _) = await pumpApp(tester);

        expect(find.byTooltip('Bildirimler, 2 okunmamış'), findsOneWidget);
        expect(tester.widget<Badge>(bellBadge()).isLabelVisible, isTrue);
        expect(
          find.descendant(of: bellBadge(), matching: find.text('2')),
          findsOneWidget,
        );
        expect(local.permissionRequests, 1);
      },
    );

    testWidgets(
      'liste: okunmamışlar işaretli; dokununca okundu ve ilgili ekran',
      (tester) async {
        final (repo, _, _) = await pumpApp(tester);

        await tester.tap(find.byTooltip('Bildirimler, 2 okunmamış'));
        await tester.pumpAndSettle();
        expect(find.byType(NotificationsScreen), findsOneWidget);
        expect(_unreadDot, findsNWidgets(2));

        await tester.tap(find.text('Bildirim 3'));
        await tester.pumpAndSettle();

        expect(find.byType(ClaimsScreen), findsOneWidget); // /gelen-talepler
        expect(
          // Widget testinde zaman sahte; repository'nin zamanlayıcısı gerçek
          // zamanda beklenir.
          (await tester.runAsync(repo.getNotifications))!
              .firstWhere((n) => n.id == 3)
              .isRead,
          isTrue,
        );
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(_unreadDot, findsOneWidget);
      },
    );

    testWidgets('Tümünü okundu say: işaretler ve rozet kalkar', (tester) async {
      await pumpApp(tester);

      await tester.tap(find.byTooltip('Bildirimler, 2 okunmamış'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tümünü okundu say'));
      await tester.pumpAndSettle();
      expect(_unreadDot, findsNothing);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Bildirimler'), findsOneWidget);
      expect(tester.widget<Badge>(bellBadge()).isLabelVisible, isFalse);
    });

    testWidgets('bildirim yoksa boş durum', (tester) async {
      await pumpApp(tester, start: []);

      await tester.tap(find.byTooltip('Bildirimler'));
      await tester.pumpAndSettle();
      expect(find.text('Bildirim yok'), findsOneWidget);
    });

    testWidgets('telefondaki yerel bildirime dokununca ilgili ekran açılır', (
      tester,
    ) async {
      final (_, local, _) = await pumpApp(tester);

      local.tap('/taleplerim');
      await tester.pumpAndSettle();

      expect(find.byType(ClaimsScreen), findsOneWidget);
    });

    testWidgets(
      'uygulama açıkken 30 sn\'de bir kontrol: yeni bildirim gösterilir',
      (tester) async {
        final (repo, local, _) = await pumpApp(tester);

        repo.add(
          _n(9, type: NotificationType.claimApproved, link: '/taleplerim'),
        );
        await tester.pump(notificationPollInterval);
        await tester.pumpAndSettle();

        expect(local.shown.map((s) => s.$1.id), [9]);
        expect(find.byTooltip('Bildirimler, 3 okunmamış'), findsOneWidget);
      },
    );

    testWidgets('SignalR Notify: anlık bildirim rozete ve telefona düşer', (
      tester,
    ) async {
      final (_, local, chat) = await pumpApp(tester);

      chat.notify(_n(20, type: NotificationType.claimReceived));
      await tester.pumpAndSettle();

      expect(local.shown.map((s) => s.$1.id), [20]);
      expect(find.byTooltip('Bildirimler, 3 okunmamış'), findsOneWidget);
    });

    testWidgets('açık sohbetin mesajı: listede var, telefonda bildirim yok', (
      tester,
    ) async {
      final (_, local, chat) = await pumpApp(tester);
      await chat.joinClaim(7); // kullanıcı 7 numaralı sohbette

      chat.notify(
        _n(21, type: NotificationType.messageReceived, link: '/claims/7/chat'),
      );
      chat.notify(
        _n(22, type: NotificationType.messageReceived, link: '/claims/8/chat'),
      );
      await tester.pumpAndSettle();

      expect(local.shown.map((s) => s.$1.id), [22]);
      expect(find.byTooltip('Bildirimler, 4 okunmamış'), findsOneWidget);
    });

    testWidgets('küçük ekranda (iPhone SE) taşma yok', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byTooltip('Bildirimler, 2 okunmamış'));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
