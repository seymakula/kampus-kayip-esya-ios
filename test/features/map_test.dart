import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/app/providers/auth_provider.dart';
import 'package:kampus_kayip_esya/app/providers/chat_providers.dart';
import 'package:kampus_kayip_esya/app/providers/core_providers.dart';
import 'package:kampus_kayip_esya/app/router/app_router.dart';
import 'package:kampus_kayip_esya/app/router/app_routes.dart';
import 'package:kampus_kayip_esya/app/theme/app_theme.dart';
import 'package:kampus_kayip_esya/data/mock/mock_data.dart';
import 'package:kampus_kayip_esya/data/models/models.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_claim_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_item_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_message_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_notification_repository.dart';
import 'package:kampus_kayip_esya/features/create_item/device_services.dart';
import 'package:kampus_kayip_esya/features/map/map_providers.dart';
import 'package:kampus_kayip_esya/features/onboarding/onboarding_prefs.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_chat_service.dart';
import '../helpers/signed_in.dart';

class _FakeLocation implements LocationService {
  _FakeLocation(this.result);
  final LocationResult result;
  var settingsOpened = false;

  @override
  Future<LocationResult> current() async => result;

  @override
  Future<void> openSettings() async => settingsOpened = true;
}

/// Web'deki gibi binaların koordinatı girilmemiş depo.
class _NoCoordinatesRepo extends MockItemRepository {
  _NoCoordinatesRepo() : super(latency: Duration.zero);

  @override
  Future<List<Location>> getLocations() async => [
    for (final l in await super.getLocations())
      Location(id: l.id, building: l.building, floorOrRoom: l.floorOrRoom),
  ];

  @override
  Future<PagedResult<Item>> getItems({
    ItemType? type,
    String? query,
    int? categoryId,
    int? locationId,
    DateTime? since,
    int page = 1,
    int pageSize = 10,
  }) async {
    final r = await super.getItems(type: type, page: page, pageSize: pageSize);
    return PagedResult(
      items: [
        for (final i in r.items)
          i.copyWith(
            location: Location(
              id: i.location.id,
              building: i.location.building,
            ),
          ),
      ],
      page: r.page,
      pageSize: r.pageSize,
      totalCount: r.totalCount,
    );
  }
}

Future<void> _pumpMap(
  WidgetTester tester, {
  LocationService? location,
  MockItemRepository? repo,
  String initialLocation = AppRoutes.map,
}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'onboarding_seen': true});
  final router = createAppRouter(
    onboardingPrefs: OnboardingPrefs(await SharedPreferences.getInstance()),
    initialLocation: initialLocation,
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith(SignedInAuth.new),
        chatServiceProvider.overrideWithValue(FakeChatService()),
        mapTilesEnabledProvider.overrideWithValue(false),
        locationServiceProvider.overrideWithValue(
          location ?? _FakeLocation(const LocationDenied()),
        ),
        itemRepositoryProvider.overrideWithValue(
          repo ?? MockItemRepository(latency: Duration.zero),
        ),
        messageRepositoryProvider.overrideWithValue(
          MockMessageRepository(latency: Duration.zero),
        ),
        claimRepositoryProvider.overrideWithValue(
          MockClaimRepository(latency: Duration.zero),
        ),
        notificationRepositoryProvider.overrideWithValue(
          MockNotificationRepository(latency: Duration.zero),
        ),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _pin(String building) =>
    find.bySemanticsLabel(RegExp('^${RegExp.escape(building)}:'));

void main() {
  group('groupByBuilding', () {
    Item item(int id, ItemType type, Location at) => Item(
      id: id,
      type: type,
      status: ItemStatus.published,
      title: 'İlan $id',
      category: mockCategories.first,
      location: at,
      eventDate: DateTime(2026, 12, 1),
      createdAt: DateTime(2026, 12, 1),
    );

    const library = Location(id: 1, building: 'Kütüphane');
    const canteen = Location(id: 2, building: 'Kantin');
    final locations = [
      const Location(id: 1, building: 'Kütüphane', latitude: 39, longitude: 32),
      canteen,
    ];

    test('koordinat bina listesinden alınır, ilanlar binada toplanır', () {
      final g = groupByBuilding([
        item(1, ItemType.lost, library),
        item(2, ItemType.found, library),
        item(3, ItemType.lost, canteen),
      ], locations);

      expect(g.pins, hasLength(1));
      expect(g.pins.single.location.latitude, 39);
      expect(g.pins.single.lostCount, 1);
      expect(g.pins.single.foundCount, 1);
      expect(g.unplaced.map((i) => i.id), [3]);
    });

    test('tür filtresi uygulanır', () {
      final g = groupByBuilding(
        [item(1, ItemType.lost, library), item(2, ItemType.found, library)],
        locations,
        type: ItemType.found,
      );
      expect(g.pins.single.items.map((i) => i.id), [2]);
    });

    test('bina listesinde olmayan, koordinatsız bina haritaya konmaz', () {
      final g = groupByBuilding([
        item(1, ItemType.lost, const Location(id: 9, building: 'Yeni bina')),
      ], locations);
      expect(g.pins, isEmpty);
      expect(g.unplaced, hasLength(1));
    });
  });

  group('kampüs sınırı', () {
    test('binaları payla çevreler; koordinatsız binalar sayılmaz', () {
      final b = campusBounds(const [
        Location(id: 1, building: 'A', latitude: 39.78, longitude: 32.80),
        Location(id: 2, building: 'B', latitude: 39.79, longitude: 32.81),
        Location(id: 3, building: 'C'),
      ]);
      expect(b.south, closeTo(39.78 - campusMargin, 1e-9));
      expect(b.north, closeTo(39.79 + campusMargin, 1e-9));
      expect(b.west, closeTo(32.80 - campusMargin, 1e-9));
      expect(b.east, closeTo(32.81 + campusMargin, 1e-9));
    });

    test('hiçbir binada koordinat yoksa kampüsün ortası', () {
      final b = campusBounds(const [Location(id: 1, building: 'A')]);
      expect(
        b.contains(LatLng(campusCenter.latitude, campusCenter.longitude)),
        isTrue,
      );
      expect(b.north - b.south, closeTo(2 * campusMargin, 1e-9));
    });
  });

  testWidgets('kampüsün dışındaysan nokta gösterilmez, harita kampüste kalır', (
    tester,
  ) async {
    // Ankara Kızılay: örnek kampüsün ~5 km dışında.
    await _pumpMap(
      tester,
      location: _FakeLocation(const LocationFound(39.9208, 32.8541)),
    );

    await tester.tap(find.byTooltip('Konumum'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Kampüsün dışındasın'), findsOneWidget);
    expect(find.bySemanticsLabel('Buradasın'), findsNothing);
  });

  testWidgets('ana sayfadaki Harita düğmesi haritayı açar', (tester) async {
    await _pumpMap(tester, initialLocation: AppRoutes.home);
    await tester.tap(find.byTooltip('Harita'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Harita'), findsOneWidget);
    expect(_pin('Merkez Kütüphane'), findsOneWidget);
  });

  testWidgets('işaretler binadaki ilan sayısını ve türünü söyler', (
    tester,
  ) async {
    await _pumpMap(tester);

    expect(
      find.bySemanticsLabel('Merkez Kütüphane: 3 kayıp, 1 bulunan'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Ring Durağı: 2 bulunan'), findsOneWidget);
    expect(find.bySemanticsLabel('Rektörlük: 2 kayıp'), findsOneWidget);
  });

  testWidgets('işarete dokununca binadaki ilanlar, sonra detay açılır', (
    tester,
  ) async {
    await _pumpMap(tester);

    await tester.tap(_pin('Ring Durağı'));
    await tester.pumpAndSettle();
    expect(find.text('2 bulunan'), findsOneWidget);
    expect(find.text('Siyah katlanır şemsiye'), findsOneWidget);
    expect(find.text('Gri sırt çantası'), findsOneWidget);

    await tester.tap(find.text('Siyah katlanır şemsiye'));
    await tester.pumpAndSettle();
    expect(find.text('Ring durağında bankın altında bulundu.'), findsOneWidget);
  });

  testWidgets('Kayıp filtresinde yalnızca kayıp ilanların binaları kalır', (
    tester,
  ) async {
    await _pumpMap(tester);

    await tester.tap(find.text('Kayıp'));
    await tester.pumpAndSettle();
    expect(_pin('Ring Durağı'), findsNothing);
    expect(find.bySemanticsLabel('Merkez Kütüphane: 3 kayıp'), findsOneWidget);
  });

  testWidgets('konum izni verilmezse harita kullanılmaya devam eder', (
    tester,
  ) async {
    await _pumpMap(tester, location: _FakeLocation(const LocationDenied()));

    await tester.tap(find.byTooltip('Konumum'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Konum izni verilmedi'), findsOneWidget);
    expect(find.bySemanticsLabel('Buradasın'), findsNothing);
    expect(_pin('Merkez Kütüphane'), findsOneWidget);
  });

  testWidgets('kalıcı retde Ayarlar önerilir', (tester) async {
    final location = _FakeLocation(const LocationDeniedForever());
    await _pumpMap(tester, location: location);

    await tester.tap(find.byTooltip('Konumum'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SnackBarAction, 'Ayarlar'));
    expect(location.settingsOpened, isTrue);
  });

  testWidgets('izin verilirse "buradasın" noktası görünür', (tester) async {
    await _pumpMap(
      tester,
      location: _FakeLocation(const LocationFound(39.7790, 32.8055)),
    );

    await tester.tap(find.byTooltip('Konumum'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Buradasın'), findsOneWidget);
  });

  testWidgets('binaların koordinatı yoksa ilanlar listeden açılır', (
    tester,
  ) async {
    await _pumpMap(tester, repo: _NoCoordinatesRepo());

    expect(
      find.textContaining('harita konumu henüz girilmemiş'),
      findsOneWidget,
    );
    expect(find.text('Konumu girilmemiş binalarda 18 ilan'), findsOneWidget);

    await tester.tap(find.text('Konumu girilmemiş binalarda 18 ilan'));
    await tester.pumpAndSettle();
    expect(find.text('Haritada gösterilemeyen ilanlar'), findsOneWidget);
    expect(find.text('Kahverengi deri cüzdan'), findsOneWidget);
  });
}
