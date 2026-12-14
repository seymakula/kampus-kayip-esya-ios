import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/app/providers/auth_provider.dart';
import 'package:kampus_kayip_esya/app/providers/chat_providers.dart';
import 'package:kampus_kayip_esya/app/providers/core_providers.dart';
import 'package:kampus_kayip_esya/app/router/app_router.dart';
import 'package:kampus_kayip_esya/app/router/app_routes.dart';
import 'package:kampus_kayip_esya/app/theme/app_theme.dart';
import 'package:kampus_kayip_esya/data/mock/mock_data.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_claim_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_item_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_message_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_notification_repository.dart';
import 'package:kampus_kayip_esya/features/onboarding/onboarding_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_chat_service.dart';
import '../helpers/signed_in.dart';

/// Her ekran açık ve koyu temada: yazı kontrastı WCAG AA'yı geçmeli
/// (sabit renk kaldıysa burada yakalanır).
void main() {
  // Testlerin kare harfli yazı tipi yerine uygulamanın kendi yazı tipleri.
  setUpAll(() async {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final family in manifest.cast<Map<String, dynamic>>()) {
      final loader = FontLoader(family['family'] as String);
      for (final font in family['fonts'] as List) {
        loader.addFont(rootBundle.load((font as Map)['asset'] as String));
      }
      await loader.load();
    }
  });

  const screens = {
    'giriş': AppRoutes.login,
    'kayıt': AppRoutes.register,
    'ana sayfa': AppRoutes.home,
    'ara': AppRoutes.search,
    'ilan aç': AppRoutes.createItem,
    'mesajlar': AppRoutes.messages,
    'profil': AppRoutes.profile,
    'ilanlarım': AppRoutes.myItems,
    'ilan detayı': '/items/5',
    'bildirimler': AppRoutes.notifications,
    'taleplerim': AppRoutes.myClaims,
    'gelen talepler': AppRoutes.incomingClaims,
    'sohbet': '/claims/2/chat',
    'ayarlar': AppRoutes.settings,
  };

  for (final (name, theme) in [
    ('açık', AppTheme.light),
    ('koyu', AppTheme.dark),
  ]) {
    for (final MapEntry(key: screen, value: path) in screens.entries) {
      testWidgets('$screen · $name', (tester) async {
        final handle = tester.ensureSemantics();
        tester.view.physicalSize = const Size(1170, 2532);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({'onboarding_seen': true});
        final router = createAppRouter(
          onboardingPrefs: OnboardingPrefs(
            await SharedPreferences.getInstance(),
          ),
          initialLocation: path,
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authStateProvider.overrideWith(SignedInAuth.new),
              chatServiceProvider.overrideWithValue(FakeChatService()),
              messageRepositoryProvider.overrideWithValue(
                MockMessageRepository(latency: Duration.zero),
              ),
              itemRepositoryProvider.overrideWithValue(
                MockItemRepository(latency: Duration.zero),
              ),
              claimRepositoryProvider.overrideWithValue(
                MockClaimRepository(latency: Duration.zero),
              ),
              notificationRepositoryProvider.overrideWithValue(
                // Hepsi okunmuş: denetim, zil rozetinin küçük yazısı yerine
                // arkasındaki menüyü ölçüyor (rozetin oranı 7,1).
                MockNotificationRepository(
                  latency: Duration.zero,
                  notifications: [
                    for (final n in mockNotifications) n.copyWith(isRead: true),
                  ],
                ),
              ),
            ],
            child: MaterialApp.router(theme: theme, routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }
  }
}
