import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../app/router/app_routes.dart';
import '../../app/theme/app_colors.dart';
import '../../data/models/models.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/item_card.dart';
import '../../shared/widgets/skeleton.dart';
import '../create_item/device_services.dart';
import '../search/search_providers.dart';
import 'map_providers.dart';

/// Harita görünümü: yayındaki ilanlar binalarının üstünde, bina başına bir
/// işaret. İşarete dokununca o binadaki ilanlar listelenir.
///
/// Konum izni verilmezse harita yine çalışır; yalnızca "buradayım" noktası
/// gösterilmez. Koordinatı girilmemiş binalardaki ilanlar alttaki listeden
/// açılır.
class MapScreen extends ConsumerWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(mapGroupsProvider);
    final type = ref.watch(mapTypeFilterProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Harita'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<ItemType?>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: null, label: Text('Tümü')),
                  ButtonSegment(value: ItemType.lost, label: Text('Kayıp')),
                  ButtonSegment(value: ItemType.found, label: Text('Bulunan')),
                ],
                selected: {type},
                onSelectionChanged: (s) =>
                    ref.read(mapTypeFilterProvider.notifier).set(s.first),
              ),
            ),
          ),
        ),
      ),
      body: AsyncValueView(
        value: groups,
        loading: const _MapSkeleton(),
        onRetry: () {
          ref.invalidate(mapItemsProvider);
          ref.invalidate(locationsProvider);
        },
        isEmpty: (g) => g.isEmpty,
        emptyIcon: Icons.map_outlined,
        emptyTitle: type == null
            ? 'Haritada gösterilecek ilan yok'
            : 'Bu türde ilan yok',
        emptyMessage: 'Yayındaki ilanlar burada binalarının üstünde görünür.',
        data: (g) => _MapBody(groups: g),
      ),
    );
  }
}

class _MapSkeleton extends StatelessWidget {
  const _MapSkeleton();

  @override
  Widget build(BuildContext context) => const SkeletonShimmer(
    child: SkeletonBox(
      width: double.infinity,
      height: double.infinity,
      radius: 0,
    ),
  );
}

class _MapBody extends ConsumerStatefulWidget {
  const _MapBody({required this.groups});

  final MapGroups groups;

  @override
  ConsumerState<_MapBody> createState() => _MapBodyState();
}

class _MapBodyState extends ConsumerState<_MapBody> {
  final _controller = MapController();
  LatLng? _me;
  var _locating = false;

  static LatLng _point(Location l) => LatLng(l.latitude!, l.longitude!);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _message(String text, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), action: action));
  }

  /// "Konumum": izin verilirse mavi nokta ve harita oraya kayar. İzin
  /// verilmezse harita olduğu gibi kullanılmaya devam eder.
  Future<void> _locate() async {
    setState(() => _locating = true);
    final service = ref.read(locationServiceProvider);
    final result = await service.current();
    if (!mounted) return;
    setState(() => _locating = false);
    switch (result) {
      case LocationFound(:final latitude, :final longitude):
        final me = LatLng(latitude, longitude);
        // Harita kampüse kilitli: dışarıdaysan nokta gösterilmez.
        if (!campusBounds(widget.groups.buildings).contains(me)) {
          setState(() => _me = null);
          _message('Kampüsün dışındasın; harita kampüste kalır.');
          return;
        }
        setState(() => _me = me);
        _controller.move(me, 17);
      case LocationDenied():
        _message(
          'Konum izni verilmedi. Haritayı yine de kullanabilir, '
          'binalara dokunarak ilanları görebilirsin.',
        );
      case LocationDeniedForever():
        _message(
          'Konum izni kapalı. Haritayı yine de kullanabilirsin.',
          action: SnackBarAction(
            label: 'Ayarlar',
            onPressed: service.openSettings,
          ),
        );
      case LocationServiceOff():
        _message('Konum servisleri kapalı; harita kampüste açık kalır.');
      case LocationUnavailable():
        _message('Konum alınamadı; harita kampüste açık kalır.');
    }
  }

  Future<void> _showItems({
    required String title,
    required List<Item> items,
    String? note,
  }) async {
    final opened = await showModalBottomSheet<Item>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _ItemsSheet(title: title, items: items, note: note),
    );
    if (opened != null && mounted) {
      context.push(AppRoutes.itemDetail(opened.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.groups;
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tiles = ref.watch(mapTilesEnabledProvider);
    final points = [for (final pin in g.pins) _point(pin.location)];

    return Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: LatLng(
              campusCenter.latitude,
              campusCenter.longitude,
            ),
            initialZoom: 16,
            initialCameraFit: points.isEmpty
                ? null
                : CameraFit.coordinates(
                    coordinates: points,
                    padding: const EdgeInsets.fromLTRB(56, 56, 56, 120),
                    maxZoom: 17,
                  ),
            // Kampüs sınırına kilitli: ortası kampüsün dışına kaydırılamaz.
            cameraConstraint: CameraConstraint.containCenter(
              bounds: campusBounds(g.buildings),
            ),
            minZoom: 14,
            maxZoom: 19,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            if (tiles)
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'tr.edu.ankara.kampus_kayip_esya',
                maxNativeZoom: 19,
                tileBuilder: dark ? darkModeTileBuilder : null,
              ),
            MarkerLayer(
              markers: [
                for (final pin in g.pins)
                  Marker(
                    point: _point(pin.location),
                    width: 48,
                    height: 48,
                    child: _BuildingMarker(
                      pin: pin,
                      onTap: () => _showItems(
                        title: pin.location.name,
                        items: pin.items,
                      ),
                    ),
                  ),
                if (_me case final me?)
                  Marker(
                    point: me,
                    width: 22,
                    height: 22,
                    child: Semantics(
                      label: 'Buradasın',
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: p.link,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (tiles)
              SimpleAttributionLayer.singleLink(
                text: '© OpenStreetMap katkıcıları',
                alignment: Alignment.topRight,
              ),
          ],
        ),
        if (g.pins.isEmpty)
          Positioned(
            left: 16,
            right: 16,
            top: 16,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Binaların harita konumu henüz girilmemiş. '
                  'İlanları aşağıdaki listeden açabilirsin.',
                  style: TextStyle(color: p.ink),
                ),
              ),
            ),
          ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: SafeArea(
            top: false,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: g.unplaced.isEmpty
                      ? const SizedBox.shrink()
                      : Card(
                          margin: EdgeInsets.zero,
                          child: ListTile(
                            leading: const Icon(Icons.list_alt),
                            title: Text(
                              'Konumu girilmemiş binalarda '
                              '${g.unplaced.length} ilan',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _showItems(
                              title: 'Haritada gösterilemeyen ilanlar',
                              items: g.unplaced,
                              note:
                                  'Bu binaların harita konumu henüz '
                                  'girilmemiş.',
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                FloatingActionButton(
                  heroTag: null,
                  tooltip: 'Konumum',
                  onPressed: _locating ? null : _locate,
                  child: _locating
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Binanın işareti: içindeki sayı ilan sayısı. Rengi türü söyler: hepsi
/// kayıpsa kırmızı, hepsi bulunansa yeşil, ikisi birdense koyu.
class _BuildingMarker extends StatelessWidget {
  const _BuildingMarker({required this.pin, required this.onTap});

  final BuildingPin pin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = pin.foundCount == 0
        ? p.lost
        : pin.lostCount == 0
        ? p.found
        : p.strongBg;
    final fg = pin.foundCount > 0 && pin.lostCount > 0 ? p.strongFg : p.onTag;
    final parts = [
      if (pin.lostCount > 0) '${pin.lostCount} kayıp',
      if (pin.foundCount > 0) '${pin.foundCount} bulunan',
    ];
    return Semantics(
      button: true,
      label: '${pin.location.name}: ${parts.join(', ')}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Center(
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [
                BoxShadow(blurRadius: 4, color: Color(0x55000000)),
              ],
            ),
            child: Text(
              '${pin.items.length}',
              style: TextStyle(color: fg, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bir binadaki (ya da konumsuz binalardaki) ilanlar. Seçilen ilan
/// döndürülür; detay sayfasını harita açar.
class _ItemsSheet extends StatelessWidget {
  const _ItemsSheet({required this.title, required this.items, this.note});

  final String title;
  final List<Item> items;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final lost = items.where((i) => i.type == ItemType.lost).length;
    final found = items.length - lost;
    final summary = [
      if (lost > 0) '$lost kayıp',
      if (found > 0) '$found bulunan',
    ].join(' · ');
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 2),
                Text(
                  note == null ? summary : '$summary · $note',
                  style: TextStyle(color: p.muted),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) => ItemCard(
                item: items[i],
                onTap: () => Navigator.pop(context, items[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
