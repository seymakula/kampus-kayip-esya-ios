import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/app/app.dart';
import 'package:kampus_kayip_esya/app/providers/auth_provider.dart';
import 'package:kampus_kayip_esya/app/providers/chat_providers.dart';
import 'package:kampus_kayip_esya/app/providers/core_providers.dart';
import 'package:kampus_kayip_esya/data/api/app_exception.dart';
import 'package:kampus_kayip_esya/data/models/models.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_claim_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_item_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_message_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_notification_repository.dart';
import 'package:kampus_kayip_esya/features/notifications/local_notifier.dart';
import 'package:kampus_kayip_esya/features/notifications/notification_permission.dart';
import 'package:kampus_kayip_esya/features/notifications/notifications_provider.dart';
import 'package:kampus_kayip_esya/features/onboarding/onboarding_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_auth_repository.dart';
import '../helpers/fake_chat_service.dart';
import '../helpers/fake_local_notifier.dart';
import '../helpers/signed_in.dart';

AppNotification _n(int id) => AppNotification(
  id: id,
  type: NotificationType.claimReceived,
  content: 'Bildirim $id',
  linkUrl: '/gelen-talepler',
  isRead: true,
  createdAt: DateTime.utc(2026, 12, 1).add(Duration(hours: id)),
);

/// 7 bildirim, sayfa başına 3: üç sayfa.
List<AppNotification> _seven() => [for (var i = 1; i <= 7; i++) _n(i)];

/// İkinci sayfa ilk denemede yüklenemez.
class _FlakyRepo extends MockNotificationRepository {
  _FlakyRepo()
    : super(latency: Duration.zero, pageSize: 3, notifications: _seven());

  var failures = 1;

  @override
  Future<PagedResult<AppNotification>> getNotificationsPage(int page) async {
    if (page > 1 && failures-- > 0) {
      throw const NetworkException('Sunucuya bağlanılamadı.');
    }
    return super.getNotificationsPage(page);
  }
}

/// Giriş yapmış kullanıcıyla bütün uygulama. [prompt] verilirse izin
/// açıklamasına daha önce verilmiş cevap.
Future<(FakeLocalNotifier, SharedPreferences)> _pumpApp(
  WidgetTester tester, {
  NotificationPrompt? prompt,
  MockNotificationRepository? notifications,
}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    'onboarding_seen': true,
    if (prompt != null) NotificationPromptNotifier.key: prompt.name,
  });
  FlutterSecureStorage.setMockInitialValues({
    'jwt': 'kayitli',
    'expiresAt': '2099-01-01T00:00:00.000Z',
  });
  final prefs = await SharedPreferences.getInstance();
  final local = FakeLocalNotifier();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        itemRepositoryProvider.overrideWithValue(
          MockItemRepository(latency: Duration.zero),
        ),
        claimRepositoryProvider.overrideWithValue(
          MockClaimRepository(latency: Duration.zero),
        ),
        messageRepositoryProvider.overrideWithValue(
          MockMessageRepository(latency: Duration.zero),
        ),
        notificationRepositoryProvider.overrideWithValue(
          notifications ?? MockNotificationRepository(latency: Duration.zero),
        ),
        localNotifierProvider.overrideWithValue(local),
        chatServiceProvider.overrideWithValue(FakeChatService()),
      ],
      retry: (_, _) => null,
      child: KampusKayipEsyaApp(onboardingPrefs: OnboardingPrefs(prefs)),
    ),
  );
  await tester.pumpAndSettle();
  return (local, prefs);
}

Finder get _card => find.byType(NotificationPermissionCard);

Future<void> _openNotifications(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.notifications_outlined));
  await tester.pumpAndSettle();
}

void main() {
  group('Bildirim izni açıklaması', () {
    testWidgets('ilk girişte iOS penceresi yerine önce açıklama kartı', (
      tester,
    ) async {
      final (local, _) = await _pumpApp(tester);

      expect(_card, findsOneWidget);
      expect(find.text('Bildirimleri aç'), findsOneWidget);
      expect(local.permissionRequests, 0);
    });

    testWidgets('"İzin ver" iOS penceresini açar; kart bir daha çıkmaz', (
      tester,
    ) async {
      final (local, prefs) = await _pumpApp(tester);

      await tester.tap(find.widgetWithText(TextButton, 'İzin ver'));
      await tester.pumpAndSettle();

      expect(local.permissionRequests, 1);
      expect(_card, findsNothing);
      expect(prefs.getString(NotificationPromptNotifier.key), 'accepted');
    });

    testWidgets('"Şimdi değil": kart kapanır, Bildirimler\'den açılabilir', (
      tester,
    ) async {
      final (local, prefs) = await _pumpApp(tester);

      await tester.tap(find.byTooltip('Şimdi değil'));
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(local.permissionRequests, 0);
      expect(prefs.getString(NotificationPromptNotifier.key), 'later');

      await _openNotifications(tester);
      expect(find.text('Telefon bildirimleri kapalı'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Aç'));
      await tester.pumpAndSettle();

      expect(local.permissionRequests, 1);
      expect(find.text('Telefon bildirimleri kapalı'), findsNothing);
    });

    testWidgets('daha önce izin verildiyse girişte kart yok, izin kontrolü', (
      tester,
    ) async {
      final (local, _) = await _pumpApp(
        tester,
        prompt: NotificationPrompt.accepted,
      );

      expect(_card, findsNothing);
      expect(local.permissionRequests, 1);
    });
  });

  group('Bildirim listesinde sayfalama', () {
    testWidgets('sona gelince eski bildirimler yüklenir', (tester) async {
      await _pumpApp(
        tester,
        prompt: NotificationPrompt.accepted,
        notifications: MockNotificationRepository(
          latency: Duration.zero,
          pageSize: 3,
          notifications: _seven(),
        ),
      );
      await _openNotifications(tester);

      // En yeni üstte; sonraki sayfalar liste sonuna gelince eklenir.
      expect(find.text('Bildirim 7'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Bildirim 1'), 300);
      await tester.pumpAndSettle();
      expect(find.text('Bildirim 1'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('sayfa yüklenemezse "Tekrar dene"', (tester) async {
      await _pumpApp(
        tester,
        prompt: NotificationPrompt.accepted,
        notifications: _FlakyRepo(),
      );
      await _openNotifications(tester);

      await tester.scrollUntilVisible(
        find.textContaining('Eski bildirimler yüklenemedi'),
        300,
      );
      await tester.tap(find.textContaining('Eski bildirimler yüklenemedi'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Bildirim 1'), 300);
      expect(find.text('Bildirim 1'), findsOneWidget);
    });

    test('düzenli kontrol yüklenmiş eski sayfaları silmez', () async {
      final repo = MockNotificationRepository(
        latency: Duration.zero,
        pageSize: 3,
        notifications: _seven(),
      );
      final c = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith(SignedInAuth.new),
          notificationRepositoryProvider.overrideWithValue(repo),
          localNotifierProvider.overrideWithValue(FakeLocalNotifier()),
          chatServiceProvider.overrideWithValue(FakeChatService()),
        ],
      );
      addTearDown(c.dispose);
      final notifier = c.read(notificationsProvider.notifier);
      await c.read(notificationsProvider.future);
      await notifier.loadMore();
      expect(c.read(notificationsProvider).value, hasLength(6));

      repo.add(_n(8));
      await notifier.poll();

      final ids = c.read(notificationsProvider).value!.map((n) => n.id);
      expect(ids.take(3), [8, 7, 6]);
      expect(ids, containsAll([5, 4, 3]));
      expect(notifier.hasMore, isTrue);
    });
  });

  group('Mesajlar sekmesi rozeti', () {
    testWidgets('okunmamış sohbet sayısı; sohbet açılınca kalkar', (
      tester,
    ) async {
      await _pumpApp(tester, prompt: NotificationPrompt.accepted);

      expect(find.byTooltip('Mesajlar, 1 okunmamış sohbet'), findsOneWidget);

      await tester.tap(find.byTooltip('Mesajlar, 1 okunmamış sohbet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mehmet D.'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Mesajlar'), findsOneWidget);
    });
  });
}
