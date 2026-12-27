import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../app/providers/core_providers.dart';
import '../../data/models/models.dart';
import '../search/search_providers.dart';

/// Haritada gösterilen en fazla ilan sayısı. Web liste ucu sayfa başına en
/// fazla 50 ilan verir; harita birkaç sayfayı arka arkaya ister.
const mapItemLimit = 200;
const _pageSize = 50;

/// Kampüsün ortası: hiçbir binanın koordinatı yoksa harita buradan açılır.
const campusCenter = (latitude: 39.7790, longitude: 32.8055);

/// Harita kampüs sınırının bu kadar dışına (derece, ~1 km) kaydırılabilir.
const campusMargin = 0.01;

/// Haritanın kaydırılabileceği alan: koordinatı girilmiş bütün binaları
/// (yoksa kampüsün ortasını) [campusMargin] payla çevreleyen dikdörtgen.
LatLngBounds campusBounds(Iterable<Location> buildings) {
  final points = [
    for (final l in buildings)
      if (l.hasCoordinates) LatLng(l.latitude!, l.longitude!),
  ];
  if (points.isEmpty) {
    points.add(LatLng(campusCenter.latitude, campusCenter.longitude));
  }
  final b = LatLngBounds.fromPoints(points);
  return LatLngBounds(
    LatLng(b.south - campusMargin, b.west - campusMargin),
    LatLng(b.north + campusMargin, b.east + campusMargin),
  );
}

/// Haritadaki ilanlar: yayındaki tüm ilanlar (Kayıp ve Bulunan birlikte),
/// en fazla [mapItemLimit].
final mapItemsProvider = FutureProvider.autoDispose<List<Item>>((ref) async {
  final repo = ref.watch(itemRepositoryProvider);
  final items = <Item>[];
  for (var page = 1; items.length < mapItemLimit; page++) {
    final result = await repo.getItems(page: page, pageSize: _pageSize);
    items.addAll(result.items);
    if (!result.hasMore || result.items.isEmpty) break;
  }
  return items.take(mapItemLimit).toList();
});

/// Haritadaki tür filtresi; `null` = hepsi.
class MapTypeFilter extends Notifier<ItemType?> {
  @override
  ItemType? build() => null;

  void set(ItemType? type) => state = type;
}

final mapTypeFilterProvider = NotifierProvider<MapTypeFilter, ItemType?>(
  MapTypeFilter.new,
);

/// Bir binanın haritadaki işareti: bina ve oradaki ilanlar.
class BuildingPin {
  const BuildingPin(this.location, this.items);

  final Location location;
  final List<Item> items;

  int get lostCount => items.where((i) => i.type == ItemType.lost).length;
  int get foundCount => items.length - lostCount;
}

/// İlanların binalara dağılımı. Koordinatı girilmemiş binalardaki ilanlar
/// haritaya konamaz; [unplaced] listesinde ayrıca gösterilir.
class MapGroups {
  const MapGroups({
    required this.pins,
    required this.unplaced,
    this.buildings = const [],
  });

  final List<BuildingPin> pins;
  final List<Item> unplaced;

  /// Bütün binalar (filtreden bağımsız); kampüs sınırı bunlardan çıkar.
  final List<Location> buildings;

  bool get isEmpty => pins.isEmpty && unplaced.isEmpty;
}

/// İlanları binaya göre toplar. Koordinat bina listesinden alınır (liste
/// ucu ilanla birlikte koordinat göndermez); bina listesinde olmayan ya da
/// koordinatı boş binalar [MapGroups.unplaced]'e düşer.
MapGroups groupByBuilding(
  List<Item> items,
  List<Location> locations, {
  ItemType? type,
}) {
  final byId = {for (final l in locations) l.id: l};
  final grouped = <int, List<Item>>{};
  final unplaced = <Item>[];
  for (final item in items) {
    if (type != null && item.type != type) continue;
    final location = byId[item.location.id] ?? item.location;
    if (location.hasCoordinates) {
      (grouped[location.id] ??= []).add(item);
    } else {
      unplaced.add(item);
    }
  }
  final pins = [
    for (final e in grouped.entries)
      BuildingPin(byId[e.key] ?? e.value.first.location, e.value),
  ]..sort((a, b) => b.items.length.compareTo(a.items.length));
  return MapGroups(pins: pins, unplaced: unplaced, buildings: locations);
}

/// Haritanın verisi: ilanlar ve binalar birlikte yüklenir.
final mapGroupsProvider = Provider.autoDispose<AsyncValue<MapGroups>>((ref) {
  final items = ref.watch(mapItemsProvider);
  final locations = ref.watch(locationsProvider);
  final type = ref.watch(mapTypeFilterProvider);
  return switch ((items, locations)) {
    // Yenilenirken eski veri ekranda kalır.
    (AsyncValue(value: final list?), AsyncValue(value: final all?)) =>
      AsyncData(groupByBuilding(list, all, type: type)),
    // "Tekrar dene" sonrası hata değil, yeniden yükleniyor görünür.
    (AsyncValue(isLoading: true), _) ||
    (_, AsyncValue(isLoading: true)) => const AsyncLoading(),
    (AsyncValue(:final error?, :final stackTrace), _) ||
    (
      _,
      AsyncValue(:final error?, :final stackTrace),
    ) => AsyncError(error, stackTrace ?? StackTrace.current),
    _ => const AsyncLoading(),
  };
});

/// Harita döşemeleri (OpenStreetMap) internetten yüklenir. Testlerde
/// kapatılır; işaretler ve listeler döşemesiz de çalışır.
final mapTilesEnabledProvider = Provider<bool>((ref) => true);
