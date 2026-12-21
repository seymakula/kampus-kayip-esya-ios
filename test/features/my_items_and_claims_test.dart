import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/app/providers/chat_providers.dart';
import 'package:kampus_kayip_esya/app/providers/core_providers.dart';
import 'package:kampus_kayip_esya/app/router/app_router.dart';
import 'package:kampus_kayip_esya/app/router/app_routes.dart';
import 'package:kampus_kayip_esya/app/theme/app_theme.dart';
import 'package:kampus_kayip_esya/data/api/app_exception.dart';
import 'package:kampus_kayip_esya/data/mock/mock_data.dart';
import 'package:kampus_kayip_esya/data/models/models.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_claim_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_item_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_message_repository.dart';
import 'package:kampus_kayip_esya/features/claims/claims_screen.dart';
import 'package:kampus_kayip_esya/features/my_items/my_items_screen.dart';
import 'package:kampus_kayip_esya/features/onboarding/onboarding_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_chat_service.dart';

/// Mock kullanıcının ilanlarına iki talep: aynı ilana (4) iki bekleyen.
List<Claim> _claims() => [
  Claim(
    id: 1,
    status: ClaimStatus.pending,
    itemId: 4,
    itemTitle: 'Öğrenci kimlik kartı',
    itemStatus: ItemStatus.published,
    verificationQuestion:
        'Kartın üzerindeki öğrenci numarasının son 3 hanesi nedir?',
    verificationAnswer: '145',
    message: 'Spor salonunda düşürdüm.',
    claimantName: 'Elif Y.',
    canDecide: true,
    createdAt: DateTime.utc(2026, 12, 1),
  ),
  Claim(
    id: 2,
    status: ClaimStatus.pending,
    itemId: 4,
    itemTitle: 'Öğrenci kimlik kartı',
    itemStatus: ItemStatus.published,
    verificationQuestion:
        'Kartın üzerindeki öğrenci numarasının son 3 hanesi nedir?',
    verificationAnswer: '981',
    claimantName: 'Can Ö.',
    canDecide: true,
    createdAt: DateTime.utc(2026, 12, 2),
  ),
  Claim(
    id: 3,
    status: ClaimStatus.pending,
    itemId: 3,
    itemTitle: 'AirPods kutusu',
    itemStatus: ItemStatus.published,
    verificationAnswer: 'Ay çıkartması',
    claimantName: 'Şeyma K.',
    isMine: true,
    createdAt: DateTime.utc(2026, 12, 3),
  ),
];

/// İlanlarım'ı verilen listeyle döndürür (ret sebebi, boş liste).
class _MyItemsRepo extends MockItemRepository {
  _MyItemsRepo(this.mine) : super(latency: Duration.zero);

  final List<Item> mine;

  @override
  Future<List<Item>> getMyItems() async => mine;
}

/// Onay isteğinde sunucu "başka yerden karar verildi" (409) der.
class _ConflictClaims extends MockClaimRepository {
  _ConflictClaims() : super(latency: Duration.zero, claims: _claims());

  @override
  Future<Claim> approveClaim(int claimId) async =>
      throw const ServerException(409, 'Bu talep için zaten karar verilmiş.');
}

Future<void> _pumpAt(
  WidgetTester tester,
  String location, {
  MockItemRepository? items,
  MockClaimRepository? claims,
}) async {
  tester.view.physicalSize = const Size(1170, 2532); // iPhone boyutu
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({'onboarding_seen': true});
  final prefs = OnboardingPrefs(await SharedPreferences.getInstance());
  final router = createAppRouter(
    onboardingPrefs: prefs,
    initialLocation: location,
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        itemRepositoryProvider.overrideWithValue(
          items ?? MockItemRepository(latency: Duration.zero),
        ),
        claimRepositoryProvider.overrideWithValue(
          claims ??
              MockClaimRepository(latency: Duration.zero, claims: _claims()),
        ),
        chatServiceProvider.overrideWithValue(FakeChatService()),
        messageRepositoryProvider.overrideWithValue(
          MockMessageRepository(latency: Duration.zero),
        ),
      ],
      retry: (_, _) => null,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

/// İlanlarım'ın dikey listesi (filtre satırı da kaydırılabilir).
final _list = find
    .descendant(
      of: find.byType(MyItemsScreen),
      matching: find.byType(Scrollable),
    )
    .first;

Finder _incomingCard(String claimant) => find.ancestor(
  of: find.textContaining(claimant),
  matching: find.byType(Card),
);

Future<void> _decide(
  WidgetTester tester,
  String claimant,
  String action,
) async {
  final button = find.descendant(
    of: _incomingCard(claimant),
    matching: find.widgetWithText(
      action == 'Onayla' ? FilledButton : OutlinedButton,
      action,
    ),
  );
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  // Onay penceresi.
  await tester.tap(find.widgetWithText(TextButton, action));
  await tester.pumpAndSettle();
}

void main() {
  group('İlanlarım', () {
    final own = mockItems.where((i) => i.isOwner).toList();

    testWidgets('kendi ilanlarım durumlarıyla listelenir', (tester) async {
      await _pumpAt(tester, AppRoutes.myItems);

      expect(find.byType(MyItemsScreen), findsOneWidget);
      for (final item in own.take(3)) {
        await tester.scrollUntilVisible(
          find.text(item.title),
          200,
          scrollable: _list,
        );
        expect(find.text(item.title), findsOneWidget);
      }
      expect(find.text('Onay bekliyor').evaluate(), isNotEmpty);
    });

    testWidgets('durum filtresi', (tester) async {
      await _pumpAt(tester, AppRoutes.myItems);
      final pendingCount = own
          .where((i) => i.status == ItemStatus.pending)
          .length;

      await tester.tap(
        find.widgetWithText(ChoiceChip, 'Onay bekliyor ($pendingCount)'),
      );
      await tester.pumpAndSettle();

      for (final item in own) {
        expect(
          find.text(item.title),
          item.status == ItemStatus.pending ? findsOneWidget : findsNothing,
          reason: item.title,
        );
      }
    });

    testWidgets('talep bekleyen ilanda kısayol Gelen talepler\'i açar', (
      tester,
    ) async {
      await _pumpAt(tester, AppRoutes.myItems);

      final chip = find.widgetWithText(ActionChip, '2 talep bekliyor');
      await tester.scrollUntilVisible(chip, 200, scrollable: _list);
      await tester.tap(chip);
      await tester.pumpAndSettle();

      expect(find.byType(ClaimsScreen), findsOneWidget);
      expect(find.textContaining('Elif Y.'), findsOneWidget);
    });

    testWidgets('ilana dokununca detay açılır', (tester) async {
      await _pumpAt(tester, AppRoutes.myItems);

      await tester.tap(find.text(own.first.title).first);
      await tester.pumpAndSettle();

      expect(find.widgetWithText(AppBar, 'İlan Detayı'), findsOneWidget);
    });

    testWidgets('reddedilen ilanda görevlinin ret sebebi görünür', (
      tester,
    ) async {
      final rejected = own.first.copyWith(
        status: ItemStatus.rejected,
        rejectionReason: 'Fotoğrafta kişisel bilgi görünüyor.',
      );
      await _pumpAt(tester, AppRoutes.myItems, items: _MyItemsRepo([rejected]));

      expect(
        find.text('Ret sebebi: Fotoğrafta kişisel bilgi görünüyor.'),
        findsOneWidget,
      );
    });

    testWidgets('hiç ilan yoksa "İlk ilanını aç" Yeni İlan\'ı açar', (
      tester,
    ) async {
      await _pumpAt(tester, AppRoutes.myItems, items: _MyItemsRepo(const []));

      await tester.tap(find.text('İlk ilanını aç'));
      await tester.pumpAndSettle();
      expect(find.text('Adım 1/4 · Tür'), findsOneWidget);
    });
  });

  group('Talepler', () {
    testWidgets('Taleplerim sekmesinde gönderdiğim talep', (tester) async {
      await _pumpAt(tester, AppRoutes.myClaims);

      expect(find.text('AirPods kutusu'), findsOneWidget);
      expect(find.text('Cevabın: Ay çıkartması'), findsOneWidget);
    });

    testWidgets('talebe dokununca ilanın detayı açılır', (tester) async {
      await _pumpAt(tester, AppRoutes.myClaims);

      await tester.tap(find.text('AirPods kutusu'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'İlan Detayı'), findsOneWidget);
    });

    testWidgets('onaylanan talepte "Mesajlaş" sohbeti açar', (tester) async {
      final approved = _claims()[2].copyWith(status: ClaimStatus.approved);
      await _pumpAt(
        tester,
        AppRoutes.myClaims,
        claims: MockClaimRepository(latency: Duration.zero, claims: [approved]),
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Mesajlaş'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('başka yerden karar verilmişse sunucunun mesajı görünür', (
      tester,
    ) async {
      await _pumpAt(
        tester,
        AppRoutes.incomingClaims,
        claims: _ConflictClaims(),
      );

      await _decide(tester, 'Elif Y.', 'Onayla');
      expect(find.text('Bu talep için zaten karar verilmiş.'), findsOneWidget);
      // Karar verilmedi: düğmeler duruyor.
      expect(
        find.descendant(
          of: _incomingCard('Elif Y.'),
          matching: find.widgetWithText(FilledButton, 'Onayla'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Gelen talepler: soru, cevap, not ve rozet', (tester) async {
      await _pumpAt(tester, AppRoutes.incomingClaims);

      expect(find.textContaining('Elif Y.'), findsOneWidget);
      expect(find.text('145'), findsOneWidget);
      expect(find.text('Not: Spor salonunda düşürdüm.'), findsOneWidget);
      expect(
        find.text('Kartın üzerindeki öğrenci numarasının son 3 hanesi nedir?'),
        findsNWidgets(2),
      );
      // Sekme rozeti: 2 bekleyen.
      expect(
        find.descendant(of: find.byType(Tab), matching: find.text('2')),
        findsOneWidget,
      );
    });

    testWidgets('onaylanınca diğer talep reddedilir, düğmeler kalkar', (
      tester,
    ) async {
      await _pumpAt(tester, AppRoutes.incomingClaims);

      await _decide(tester, 'Elif Y.', 'Onayla');

      expect(find.text('Talep onaylandı.'), findsOneWidget);
      expect(
        find.descendant(
          of: _incomingCard('Elif Y.'),
          matching: find.text('Onaylandı'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _incomingCard('Can Ö.'),
          matching: find.text('Reddedildi'),
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(FilledButton, 'Onayla'), findsNothing);
    });

    testWidgets('reddet: yalnızca o talep reddedilir', (tester) async {
      await _pumpAt(tester, AppRoutes.incomingClaims);

      await _decide(tester, 'Can Ö.', 'Reddet');

      expect(find.text('Talep reddedildi.'), findsOneWidget);
      expect(
        find.descendant(
          of: _incomingCard('Can Ö.'),
          matching: find.text('Reddedildi'),
        ),
        findsOneWidget,
      );
      // Elif'in talebi hâlâ karar bekliyor.
      expect(
        find.descendant(
          of: _incomingCard('Elif Y.'),
          matching: find.widgetWithText(FilledButton, 'Onayla'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('onay penceresinde Vazgeç: hiçbir şey değişmez', (
      tester,
    ) async {
      await _pumpAt(tester, AppRoutes.incomingClaims);

      final approve = find.descendant(
        of: _incomingCard('Elif Y.'),
        matching: find.widgetWithText(FilledButton, 'Onayla'),
      );
      await tester.tap(approve);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('diğer bekleyen talepler reddedilecek'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Vazgeç'));
      await tester.pumpAndSettle();

      expect(approve, findsOneWidget);
    });

    testWidgets('küçük ekranda (iPhone SE) taşma yok', (tester) async {
      await _pumpAt(tester, AppRoutes.incomingClaims);
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
