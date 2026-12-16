import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/app/app.dart';
import 'package:kampus_kayip_esya/app/providers/auth_provider.dart';
import 'package:kampus_kayip_esya/app/providers/chat_providers.dart';
import 'package:kampus_kayip_esya/app/providers/connectivity_provider.dart';
import 'package:kampus_kayip_esya/app/providers/core_providers.dart';
import 'package:kampus_kayip_esya/data/api/app_exception.dart';
import 'package:kampus_kayip_esya/data/chat/chat_service.dart';
import 'package:kampus_kayip_esya/data/models/models.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_claim_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_message_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_notification_repository.dart';
import 'package:kampus_kayip_esya/features/auth/login_screen.dart';
import 'package:kampus_kayip_esya/features/home/home_screen.dart';
import 'package:kampus_kayip_esya/features/messages/chat_controller.dart';
import 'package:kampus_kayip_esya/features/notifications/local_notifier.dart';
import 'package:kampus_kayip_esya/features/onboarding/onboarding_prefs.dart';
import 'package:kampus_kayip_esya/shared/widgets/item_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_chat_service.dart';
import '../helpers/fake_item_repository.dart';
import '../helpers/fake_local_notifier.dart';
import '../helpers/signed_in.dart';

const _bannerText = 'İnternet bağlantısı yok';

Message _m(int id, {String sender = 'u4'}) => Message(
  id: id,
  claimId: 2,
  senderId: sender,
  senderName: 'X',
  text: 'm$id',
  sentAt: DateTime.utc(2026, 12, 14, 9).add(Duration(minutes: id)),
);

void main() {
  group('internet yok şeridi (uygulama)', () {
    late StreamController<bool> network;
    late FakeItemRepository items;
    late FakeAuthRepository auth;

    Future<void> pumpApp(WidgetTester tester, {required bool online}) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(top: 141);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'onboarding_seen': true});
      FlutterSecureStorage.setMockInitialValues({
        'jwt': 'kayitli',
        'expiresAt': '2099-01-01T00:00:00.000Z',
      });
      network = StreamController<bool>()..add(online);
      addTearDown(network.close);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            onlineProvider.overrideWith((ref) => network.stream),
            authRepositoryProvider.overrideWithValue(auth),
            itemRepositoryProvider.overrideWithValue(items),
            claimRepositoryProvider.overrideWithValue(
              MockClaimRepository(latency: Duration.zero),
            ),
            notificationRepositoryProvider.overrideWithValue(
              MockNotificationRepository(latency: Duration.zero),
            ),
            localNotifierProvider.overrideWithValue(FakeLocalNotifier()),
            chatServiceProvider.overrideWithValue(FakeChatService()),
          ],
          child: KampusKayipEsyaApp(
            onboardingPrefs: OnboardingPrefs(
              await SharedPreferences.getInstance(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    setUp(() {
      items = FakeItemRepository();
      auth = FakeAuthRepository();
    });

    testWidgets('kopunca görünür, eski liste kalır; gelince kaybolur ve '
        'açık ekran tazelenir', (tester) async {
      await pumpApp(tester, online: true);
      expect(find.text(_bannerText), findsNothing);
      final before = items.requestedPages.length;

      network.add(false);
      await tester.pumpAndSettle();
      expect(find.text(_bannerText), findsOneWidget);
      expect(find.byType(ItemCard), findsWidgets);
      expect(items.requestedPages.length, before);
      // Şerit çentiğin altında, üst menü de hemen şeridin altında.
      expect(tester.getTopLeft(find.text(_bannerText)).dy, greaterThan(47));
      expect(tester.takeException(), isNull);

      network.add(true);
      await tester.pumpAndSettle();
      expect(find.text(_bannerText), findsNothing);
      expect(items.requestedPages.length, greaterThan(before));
    });

    testWidgets('hata ekranı bağlantı gelince kendiliğinden düzelir', (
      tester,
    ) async {
      items.failingPages.add(1);
      await pumpApp(tester, online: false);
      expect(find.text('Bağlantı kurulamadı'), findsOneWidget);

      items.failingPages.clear();
      network.add(true);
      await tester.pumpAndSettle();
      expect(find.text('Bağlantı kurulamadı'), findsNothing);
      expect(find.byType(ItemCard), findsWidgets);
    });

    testWidgets('internetsiz açılış: giriş ekranı; bağlantı gelince kayıtlı '
        'oturum geri yüklenir', (tester) async {
      auth.meError = const NetworkException('yok');
      await pumpApp(tester, online: false);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text(_bannerText), findsOneWidget);

      auth.meError = null;
      network.add(true);
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });

  group('sohbet: bağlantı yokken kaçan mesajlar', () {
    Future<(ProviderContainer, FakeChatService, MockMessageRepository)> open(
      List<Message> history,
    ) async {
      final chat = FakeChatService();
      final repo = MockMessageRepository(
        latency: Duration.zero,
        messages: history,
      );
      final c = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          onlineProvider.overrideWith((ref) => Stream.value(true)),
          authStateProvider.overrideWith(SignedInAuth.new),
          chatServiceProvider.overrideWithValue(chat),
          messageRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(c.dispose);
      c.listen(chatControllerProvider(2), (_, _) {});
      await c.read(chatControllerProvider(2).future);
      await pumpEventQueue();
      return (c, chat, repo);
    }

    List<String> texts(ProviderContainer c) => [
      for (final e in c.read(chatControllerProvider(2)).requireValue.entries)
        e.text,
    ];

    Future<void> reconnect(FakeChatService chat, void Function() missed) async {
      chat.setStatus(ChatStatus.reconnecting);
      await pumpEventQueue();
      missed();
      chat.setStatus(ChatStatus.connected);
      await pumpEventQueue();
    }

    test(
      'yeniden bağlanınca sırayla eklenir; gönderilemeyen sonda kalır',
      () async {
        final (c, chat, repo) = await open([_m(1)]);
        chat.sendError = const NetworkException('yok');
        await c.read(chatControllerProvider(2).notifier).send('gitmedi');

        await reconnect(chat, () {
          repo
            ..add(_m(2))
            ..add(_m(3));
          chat.emit(_m(3)); // hub'dan önce en yenisi gelebilir
        });

        expect(texts(c), ['m1', 'm2', 'm3', 'gitmedi']);
      },
    );

    test(
      '30\'dan çok mesaj kaçtıysa son sayfadan başlanır, boşluk kalmaz',
      () async {
        final (c, chat, repo) = await open([_m(1)]);

        await reconnect(chat, () {
          for (var i = 2; i <= 41; i++) {
            repo.add(_m(i));
          }
        });
        expect(texts(c).first, 'm12');
        expect(c.read(chatControllerProvider(2)).requireValue.hasMore, isTrue);

        await c.read(chatControllerProvider(2).notifier).loadMore();
        expect(texts(c), [for (var i = 1; i <= 41; i++) 'm$i']);
      },
    );
  });
}
