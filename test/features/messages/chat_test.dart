import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/app/providers/auth_provider.dart';
import 'package:kampus_kayip_esya/app/providers/chat_providers.dart';
import 'package:kampus_kayip_esya/app/providers/core_providers.dart';
import 'package:kampus_kayip_esya/app/router/app_router.dart';
import 'package:kampus_kayip_esya/app/router/app_routes.dart';
import 'package:kampus_kayip_esya/app/theme/app_theme.dart';
import 'package:kampus_kayip_esya/data/api/app_exception.dart';
import 'package:kampus_kayip_esya/data/chat/chat_service.dart';
import 'package:kampus_kayip_esya/data/models/models.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_claim_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_item_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_message_repository.dart';
import 'package:kampus_kayip_esya/features/messages/chat_controller.dart';
import 'package:kampus_kayip_esya/features/messages/chat_screen.dart';
import 'package:kampus_kayip_esya/features/messages/conversations_provider.dart';
import 'package:kampus_kayip_esya/features/onboarding/onboarding_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_chat_service.dart';
import '../../helpers/signed_in.dart';

/// Mock veride onaylı sohbet: talep 2 ("Gri sırt çantası"), karşı taraf
/// Mehmet D. (u4), mock kullanıcı u1.
const _claimId = 2;

Message _m(int id, String sender, String text, DateTime at) => Message(
  id: id,
  claimId: _claimId,
  senderId: sender,
  senderName: sender == 'u1' ? 'Şeyma K.' : 'Mehmet D.',
  text: text,
  sentAt: at,
);

({
  ProviderContainer container,
  FakeChatService chat,
  MockMessageRepository messages,
})
_container({List<Message>? history}) {
  final chat = FakeChatService(echoAs: (id: 'u1', name: 'Şeyma K.'));
  final messages = MockMessageRepository(
    latency: Duration.zero,
    messages: history,
  );
  final container = ProviderContainer(
    overrides: [
      authStateProvider.overrideWith(SignedInAuth.new),
      chatServiceProvider.overrideWithValue(chat),
      messageRepositoryProvider.overrideWithValue(messages),
      claimRepositoryProvider.overrideWithValue(
        MockClaimRepository(latency: Duration.zero),
      ),
      itemRepositoryProvider.overrideWithValue(
        MockItemRepository(latency: Duration.zero),
      ),
    ],
  );
  addTearDown(container.dispose);
  return (container: container, chat: chat, messages: messages);
}

Future<ChatState> _open(ProviderContainer c) {
  c.listen(chatControllerProvider(_claimId), (_, _) {});
  return c.read(chatControllerProvider(_claimId).future);
}

ChatState _state(ProviderContainer c) =>
    c.read(chatControllerProvider(_claimId)).requireValue;

final _unreadDot = find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == 'Okunmamış mesaj',
);

void main() {
  group('ChatController', () {
    test(
      'açılınca geçmiş yüklenir, sohbete katılınır, okundu sayılır',
      () async {
        final t = _container();
        expect(await t.messages.getUnreadConversationIds(), contains(_claimId));

        final state = await _open(t.container);
        await pumpEventQueue();

        expect(state.entries.map((e) => e.text), [
          'Merhaba, çanta bende olabilir mi diye yazdım.',
          'Evet, ön cepteki powerbank doğru. Yarın 12:00 gibi yemekhane önünde buluşalım mı?',
          'Olur, teşekkürler!',
        ]);
        expect(state.entries.map((e) => e.mine), [false, true, false]);
        expect(state.hasMore, isFalse);
        expect(t.chat.joined, [_claimId]);
        expect(t.chat.activeClaimId, _claimId);
        expect(await t.messages.getUnreadConversationIds(), isEmpty);
      },
    );

    test(
      'iyimser gönderim: önce "gönderiliyor", sunucudan dönünce normal',
      () async {
        final t = _container();
        await _open(t.container);
        final ctrl = t.container.read(
          chatControllerProvider(_claimId).notifier,
        );

        final sending = ctrl.send('  Yarın 12:00 uygun  ');
        // Hub'a gitmeden önce satır listede, gönderiliyor.
        final pending = _state(t.container).entries.last;
        expect(pending.text, 'Yarın 12:00 uygun');
        expect(pending.state, SendState.sending);
        expect(pending.key, isNegative);

        await sending;
        await pumpEventQueue();
        final sent = _state(t.container).entries.last;
        expect(sent.state, SendState.sent);
        expect(sent.key, isPositive); // sunucunun id'si
        expect(
          _state(t.container).entries
              .where((e) => e.text == 'Yarın 12:00 uygun'),
          hasLength(1),
        );
        expect(t.chat.sent.single, (_claimId, 'Yarın 12:00 uygun'));
      },
    );

    test('gönderilemezse "failed", Tekrar dene ile yeniden gider', () async {
      final t = _container();
      await _open(t.container);
      final ctrl = t.container.read(chatControllerProvider(_claimId).notifier);

      t.chat.sendError = const NetworkException('Bağlantı yok');
      await ctrl.send('Merhaba');
      final failed = _state(t.container).entries.last;
      expect(failed.state, SendState.failed);
      expect(failed.error, 'Bağlantı yok');

      t.chat.sendError = null;
      await ctrl.retry(failed);
      await pumpEventQueue();
      final last = _state(t.container).entries.last;
      expect(last.state, SendState.sent);
      expect(
        _state(t.container).entries.where((e) => e.text == 'Merhaba'),
        hasLength(1),
      );
    });

    test('karşı tarafın anlık mesajı eklenir; başka sohbetinki eklenmez; '
        'aynı mesaj iki kez gelmez', () async {
      final t = _container();
      await _open(t.container);
      final now = DateTime.now().toUtc();

      t.chat.emit(_m(50, 'u4', 'Kapıdayım', now));
      t.chat.emit(_m(50, 'u4', 'Kapıdayım', now));
      t.chat.emit(
        Message(
          id: 51,
          claimId: 99,
          senderId: 'u4',
          senderName: 'X',
          text: 'Başka sohbet',
          sentAt: now,
        ),
      );
      await pumpEventQueue();

      final texts = _state(t.container).entries.map((e) => e.text).toList();
      expect(texts.where((x) => x == 'Kapıdayım'), hasLength(1));
      expect(texts, isNot(contains('Başka sohbet')));
      expect(_state(t.container).entries.last.mine, isFalse);
    });

    test('yukarı kaydırınca before ile 30 eski mesaj daha', () async {
      final start = DateTime.utc(2026, 12, 1);
      final history = [
        for (var i = 1; i <= 45; i++)
          _m(i, i.isEven ? 'u1' : 'u4', 'm$i', start.add(Duration(minutes: i))),
      ];
      final t = _container(history: history);

      final first = await _open(t.container);
      expect(first.entries, hasLength(30));
      expect(first.entries.first.text, 'm16');
      expect(first.hasMore, isTrue);

      await t.container
          .read(chatControllerProvider(_claimId).notifier)
          .loadMore();
      final more = _state(t.container);
      expect(more.entries, hasLength(45));
      expect(more.entries.first.text, 'm1');
      expect(more.hasMore, isFalse);
    });

    test('kapanınca sohbetten çıkılır', () async {
      final t = _container();
      final sub = t.container.listen(
        chatControllerProvider(_claimId),
        (_, _) {},
      );
      await t.container.read(chatControllerProvider(_claimId).future);
      await pumpEventQueue();
      expect(t.chat.activeClaimId, _claimId);
      sub.close();
      await pumpEventQueue();
      expect(t.chat.activeClaimId, isNull);
    });
  });

  group('Sohbetler (Mesajlar listesi)', () {
    test('onaylı talepler, karşı taraf, son mesaj ve okunmamış', () async {
      final t = _container();
      final list = await t.container.read(conversationsProvider.future);

      expect(list, hasLength(1));
      final c = list.single;
      expect(c.claimId, _claimId);
      expect(c.counterpartName, 'Mehmet D.');
      expect(c.claim.itemTitle, 'Gri sırt çantası');
      expect(c.lastMessage?.text, 'Olur, teşekkürler!');
      expect(c.hasUnread, isTrue);
    });

    test(
      'anlık mesaj son mesajı günceller; sohbet açıksa okunmamış olmaz',
      () async {
        final t = _container();
        t.container.listen(conversationsProvider, (_, _) {});
        await t.container.read(conversationsProvider.future);
        t.container.read(conversationsProvider.notifier).markRead(_claimId);

        t.chat.emit(_m(60, 'u4', 'Neredesin?', DateTime.now().toUtc()));
        await pumpEventQueue();
        var c = t.container.read(conversationsProvider).requireValue.single;
        expect(c.lastMessage?.text, 'Neredesin?');
        expect(c.hasUnread, isTrue);

        await t.chat.joinClaim(_claimId);
        t.container.read(conversationsProvider.notifier).markRead(_claimId);
        t.chat.emit(_m(61, 'u4', 'Geldim', DateTime.now().toUtc()));
        await pumpEventQueue();
        c = t.container.read(conversationsProvider).requireValue.single;
        expect(c.lastMessage?.text, 'Geldim');
        expect(c.hasUnread, isFalse);
      },
    );
  });

  group('ekranlar', () {
    Future<FakeChatService> pumpApp(
      WidgetTester tester, {
      String location = AppRoutes.messages,
      FakeChatService? chat,
      MockMessageRepository? messages,
    }) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'onboarding_seen': true});
      final router = createAppRouter(
        onboardingPrefs: OnboardingPrefs(await SharedPreferences.getInstance()),
        initialLocation: location,
      );
      addTearDown(router.dispose);
      final service =
          chat ?? FakeChatService(echoAs: (id: 'u1', name: 'Şeyma K.'));
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            authStateProvider.overrideWith(SignedInAuth.new),
            chatServiceProvider.overrideWithValue(service),
            messageRepositoryProvider.overrideWithValue(
              messages ?? MockMessageRepository(latency: Duration.zero),
            ),
            claimRepositoryProvider.overrideWithValue(
              MockClaimRepository(latency: Duration.zero),
            ),
            itemRepositoryProvider.overrideWithValue(
              MockItemRepository(latency: Duration.zero),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      return service;
    }

    testWidgets('Mesajlar: sohbet satırı; dokununca sohbet açılır', (
      tester,
    ) async {
      await pumpApp(tester);

      expect(find.text('Mehmet D.'), findsOneWidget);
      expect(find.text('Gri sırt çantası'), findsOneWidget);
      expect(find.text('Olur, teşekkürler!'), findsOneWidget);
      expect(_unreadDot, findsOneWidget);

      await tester.tap(find.text('Mehmet D.'));
      await tester.pumpAndSettle();

      expect(find.byType(ChatScreen), findsOneWidget);
      // Kendi mesajım sağda, karşı tarafınki solda.
      final mine = tester.getCenter(find.textContaining('powerbank'));
      final theirs = tester.getCenter(find.text('Olur, teşekkürler!'));
      expect(mine.dx, greaterThan(theirs.dx));
      // Mesajlar 3 gün önce: gün ayracı var.
      expect(find.text('Bugün'), findsNothing);

      // Geri dönünce okunmamış işareti kalkmış.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(_unreadDot, findsNothing);
    });

    testWidgets('mesaj yaz, gönder: listede görünür, alan temizlenir', (
      tester,
    ) async {
      final chat = await pumpApp(tester, location: AppRoutes.chat(_claimId));

      final send = find.ancestor(
        of: find.byTooltip('Gönder'),
        matching: find.byType(IconButton),
      );
      expect(tester.widget<IconButton>(send).onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'Yarın 12:00 olur mu?');
      await tester.pump();
      await tester.tap(send);
      await tester.pumpAndSettle();

      expect(chat.sent.single, (_claimId, 'Yarın 12:00 olur mu?'));
      expect(find.text('Yarın 12:00 olur mu?'), findsOneWidget);
      expect(find.text('Bugün'), findsOneWidget);
      expect(find.text('Gönderiliyor…'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('gönderilemezse "Tekrar dene"; dokununca yeniden gider', (
      tester,
    ) async {
      final chat = FakeChatService(echoAs: (id: 'u1', name: 'Şeyma K.'))
        ..sendError = const NetworkException('Bağlantı yok');
      await pumpApp(tester, location: AppRoutes.chat(_claimId), chat: chat);

      await tester.enterText(find.byType(TextField), 'Merhaba');
      await tester.pump();
      await tester.tap(find.byTooltip('Gönder'));
      await tester.pumpAndSettle();
      expect(find.text('Gönderilemedi · Tekrar dene'), findsOneWidget);

      chat.sendError = null;
      await tester.tap(find.text('Gönderilemedi · Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Gönderilemedi · Tekrar dene'), findsNothing);
      expect(chat.sent, hasLength(2));
    });

    testWidgets('karşı taraftan anlık mesaj gelir; bağlantı koparsa şerit', (
      tester,
    ) async {
      final chat = await pumpApp(tester, location: AppRoutes.chat(_claimId));

      chat.emit(_m(70, 'u4', 'Yemekhanedeyim', DateTime.now().toUtc()));
      await tester.pumpAndSettle();
      expect(find.text('Yemekhanedeyim'), findsOneWidget);

      chat.setStatus(ChatStatus.reconnecting);
      await tester.pumpAndSettle();
      expect(find.text('Bağlanıyor…'), findsOneWidget);
      chat.setStatus(ChatStatus.connected);
      await tester.pumpAndSettle();
      expect(find.text('Bağlanıyor…'), findsNothing);
    });

    testWidgets('mesajsız sohbet: yönlendirme metni', (tester) async {
      await pumpApp(
        tester,
        location: AppRoutes.chat(_claimId),
        messages: MockMessageRepository(latency: Duration.zero, messages: []),
      );
      expect(find.textContaining('Henüz mesaj yok'), findsOneWidget);
    });

    test('gün ayracı yazısı', () {
      final now = DateTime(2026, 12, 12, 15);
      expect(dayLabel(DateTime(2026, 12, 12), now), 'Bugün');
      expect(dayLabel(DateTime(2026, 12, 11), now), 'Dün');
      expect(dayLabel(DateTime(2026, 12, 1), now), '1 Ara');
      expect(dayLabel(DateTime(2025, 3, 4), now), '4 Mar 2025');
    });
  });
}
