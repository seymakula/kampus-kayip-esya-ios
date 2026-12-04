import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/app/providers/core_providers.dart';
import 'package:kampus_kayip_esya/app/router/app_router.dart';
import 'package:kampus_kayip_esya/app/router/app_routes.dart';
import 'package:kampus_kayip_esya/app/theme/app_theme.dart';
import 'package:kampus_kayip_esya/data/api/app_exception.dart';
import 'package:kampus_kayip_esya/data/mock/mock_data.dart';
import 'package:kampus_kayip_esya/data/models/models.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_claim_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_item_repository.dart';
import 'package:kampus_kayip_esya/features/claims/claims_screen.dart';
import 'package:kampus_kayip_esya/features/claims/my_claims_screen.dart';
import 'package:kampus_kayip_esya/features/item_detail/item_detail_screen.dart';
import 'package:kampus_kayip_esya/features/onboarding/onboarding_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Eşleşmeleri testin belirlediği repository.
class _Items extends MockItemRepository {
  _Items({this.matches, this.detail}) : super(latency: Duration.zero);

  final List<Item>? matches;

  /// Verilirse kendi id'si için mock yerine bu ilan döner.
  final Item? detail;

  @override
  Future<Item> getItem(int id) async =>
      id == detail?.id ? detail! : super.getItem(id);

  @override
  Future<List<Item>> getMatches(Item item) async =>
      matches ?? super.getMatches(item);
}

/// İstenen hatayı fırlatan talep repository'si.
class _FailingClaims extends MockClaimRepository {
  _FailingClaims(this.error) : super(latency: Duration.zero, claims: []);

  final AppException error;

  @override
  Future<Claim> createClaim(
    int itemId, {
    required String answer,
    String? message,
  }) async => throw error;
}

Item _mock(int id) => mockItems.firstWhere((i) => i.id == id);

Future<void> _pump(
  WidgetTester tester,
  int itemId, {
  MockClaimRepository? claims,
  List<Item>? matches,
  Item? detail,
}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'onboarding_seen': true});
  final router = createAppRouter(
    onboardingPrefs: OnboardingPrefs(await SharedPreferences.getInstance()),
    initialLocation: AppRoutes.itemDetail(itemId),
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        itemRepositoryProvider.overrideWithValue(
          _Items(matches: matches, detail: detail),
        ),
        claimRepositoryProvider.overrideWithValue(
          claims ?? MockClaimRepository(latency: Duration.zero),
        ),
      ],
      retry: (_, _) => null,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _thisIsMine => find.widgetWithText(FilledButton, 'Bu benim');
Finder get _send => find.widgetWithText(FilledButton, 'Talebi gönder');
Finder _field(String label) => find.widgetWithText(TextFormField, label);

void main() {
  testWidgets('"Bu benim": soru görünür, cevapsız gönderilmez, '
      'gönderilince "Talebiniz iletildi" ve durum', (tester) async {
    final item = _mock(1); // başkasının bulduğu cüzdan
    await _pump(tester, item.id);

    await tester.tap(_thisIsMine);
    await tester.pumpAndSettle();
    expect(find.text('Bu eşya senin mi?'), findsOneWidget);
    expect(find.text(item.verificationQuestion!), findsOneWidget);

    await tester.tap(_send);
    await tester.pumpAndSettle();
    expect(find.text('Doğrulama sorusunun cevabını yazın.'), findsOneWidget);

    await tester.enterText(_field('Cevabın'), 'Ziraat Bankası');
    await tester.enterText(_field('Not (isteğe bağlı)'), 'Dün yemekhanede.');
    await tester.tap(_send);
    await tester.pumpAndSettle();

    expect(find.text('Talebiniz iletildi'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Tamam'));
    await tester.pumpAndSettle();

    // Düğmenin yerinde talebin durumu.
    expect(_thisIsMine, findsNothing);
    expect(find.text('Bu eşya için talebin var'), findsOneWidget);
    expect(find.text('Yanıt bekliyor'), findsOneWidget);
  });

  testWidgets('başarı penceresinden Taleplerim açılır', (tester) async {
    final item = _mock(1);
    await _pump(tester, item.id);

    await tester.tap(_thisIsMine);
    await tester.pumpAndSettle();
    await tester.enterText(_field('Cevabın'), 'Ziraat Bankası');
    await tester.tap(_send);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Taleplerim'));
    await tester.pumpAndSettle();

    expect(find.byType(ClaimsScreen), findsOneWidget);
    expect(find.byType(MyClaimsList), findsOneWidget);
    expect(find.text(item.title), findsOneWidget);
    expect(find.text('Cevabın: Ziraat Bankası'), findsOneWidget);
  });

  testWidgets('zaten talep varsa düğme yok, durum ve Taleplerim var', (
    tester,
  ) async {
    await _pump(tester, 3); // mock kullanıcının talep ettiği AirPods
    expect(_thisIsMine, findsNothing);
    expect(find.text('Bu eşya için talebin var'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Taleplerim'), findsOneWidget);
  });

  testWidgets('kendi ilanında talep alanı yok', (tester) async {
    await _pump(tester, 4); // mock kullanıcının bulduğu kimlik kartı
    expect(_thisIsMine, findsNothing);
    expect(find.text('Bu eşya için talebin var'), findsNothing);
  });

  testWidgets('409 → "Bu ilana zaten talep gönderdiniz"', (tester) async {
    await _pump(
      tester,
      1,
      claims: _FailingClaims(
        const ServerException(409, 'Bu ilan için zaten bir talebiniz var.'),
      ),
    );
    await tester.tap(_thisIsMine);
    await tester.pumpAndSettle();
    await tester.enterText(_field('Cevabın'), 'Ziraat');
    await tester.tap(_send);
    await tester.pumpAndSettle();

    expect(find.text('Bu ilana zaten talep gönderdiniz.'), findsOneWidget);
    expect(find.text('Talebiniz iletildi'), findsNothing);
  });

  testWidgets('400 → sunucunun mesajı; alan hatası alanın altında', (
    tester,
  ) async {
    await _pump(
      tester,
      1,
      claims: _FailingClaims(
        const ServerException(
          400,
          'Kendi ilanınız için talep gönderemezsiniz.',
        ),
      ),
    );
    await tester.tap(_thisIsMine);
    await tester.pumpAndSettle();
    await tester.enterText(_field('Cevabın'), 'Ziraat');
    await tester.tap(_send);
    await tester.pumpAndSettle();
    expect(
      find.text('Kendi ilanınız için talep gönderemezsiniz.'),
      findsOneWidget,
    );
  });

  testWidgets('sunucu doğrulama hatası cevap alanının altında', (tester) async {
    await _pump(
      tester,
      1,
      claims: _FailingClaims(
        const ValidationException({
          'VerificationAnswer': ['Cevap 2–300 karakter olmalıdır.'],
        }),
      ),
    );
    await tester.tap(_thisIsMine);
    await tester.pumpAndSettle();
    await tester.enterText(_field('Cevabın'), 'Ziraat');
    await tester.tap(_send);
    await tester.pumpAndSettle();
    expect(find.text('Cevap 2–300 karakter olmalıdır.'), findsOneWidget);
  });

  testWidgets('soru gelmezse yönlendirme metni', (tester) async {
    // API soruyu yalnızca sahibine/görevliye veriyorsa (web PR öncesi).
    final noQuestion = _mock(1).copyWith(verificationQuestion: null);
    await _pump(tester, noQuestion.id, detail: noQuestion);
    await tester.tap(_thisIsMine);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('yalnızca sahibinin bilebileceği'),
      findsOneWidget,
    );
  });

  group('eşleşmeler şeridi', () {
    testWidgets('benzer ilanlar görünür, dokununca o ilan açılır', (
      tester,
    ) async {
      final lost = _mock(2);
      final match = _mock(1);
      await _pump(tester, lost.id, matches: [match]);

      final title = find.text('Bu eşyaya benzeyen ilanlar');
      await tester.scrollUntilVisible(
        title,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);

      final card = find.text(match.title);
      await tester.ensureVisible(card);
      await tester.tap(card);
      await tester.pumpAndSettle();
      // Üstte eşleşen (bulunan) ilanın detayı açık.
      final detail = tester.widget<ItemDetailScreen>(
        find.byType(ItemDetailScreen),
      );
      expect(detail.itemId, match.id);
      expect(find.text('Bulunduğu yer'), findsOneWidget);
    });

    testWidgets('benzer ilan yoksa şerit hiç görünmez', (tester) async {
      await _pump(tester, 2, matches: const []);
      expect(find.text('Bu eşyaya benzeyen ilanlar'), findsNothing);
    });
  });
}
