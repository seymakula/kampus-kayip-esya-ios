import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers/core_providers.dart';
import '../../app/router/app_routes.dart';
import '../../app/theme/app_colors.dart';
import '../../data/models/models.dart';
import '../../shared/utils/date_format.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/skeleton.dart';
import '../../shared/widgets/item_photo_image.dart';
import '../../shared/widgets/tag_badge.dart';
import '../claims/claim_providers.dart';

/// Kullanıcının kendi ilanları, her durumda. Yeni ilan açılınca da yenilenir.
final myItemsProvider = FutureProvider.autoDispose<List<Item>>(
  (ref) => ref.watch(itemRepositoryProvider).getMyItems(),
);

/// Durum filtresi: `null` → tümü.
const _filters = <(ItemStatus?, String)>[
  (null, 'Tümü'),
  (ItemStatus.pending, 'Onay bekliyor'),
  (ItemStatus.published, 'Yayında'),
  (ItemStatus.rejected, 'Reddedildi'),
  (ItemStatus.resolved, 'Teslim edildi'),
];

class MyItemsScreen extends ConsumerStatefulWidget {
  const MyItemsScreen({super.key});

  @override
  ConsumerState<MyItemsScreen> createState() => _MyItemsScreenState();
}

class _MyItemsScreenState extends ConsumerState<MyItemsScreen> {
  ItemStatus? _status;

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(myItemsProvider);
    // İlan başına karar bekleyen talep sayısı ("2 talep bekliyor").
    final pendingByItem = <int, int>{};
    for (final c in ref.watch(incomingClaimsProvider).value ?? <Claim>[]) {
      if (c.canDecide) {
        pendingByItem[c.itemId] = (pendingByItem[c.itemId] ?? 0) + 1;
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('İlanlarım')),
      body: AsyncValueView(
        value: items,
        loading: const CompactCardsSkeleton(),
        onRetry: () => ref.invalidate(myItemsProvider),
        isEmpty: (list) => list.isEmpty,
        emptyIcon: Icons.inventory_2_outlined,
        emptyTitle: 'Henüz ilanın yok',
        emptyMessage:
            'Kaybettiğin ya da bulduğun bir eşya için ilan açabilirsin.',
        emptyAction: FilledButton.icon(
          onPressed: () => context.go(AppRoutes.createItem),
          icon: const Icon(Icons.add),
          label: const Text('İlk ilanını aç'),
        ),
        data: (list) {
          final shown = _status == null
              ? list
              : list.where((i) => i.status == _status).toList();
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(incomingClaimsProvider);
              try {
                ref.invalidate(myItemsProvider);
                await ref.read(myItemsProvider.future);
              } catch (_) {}
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (status, label) in _filters)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(
                              '$label '
                              '(${status == null ? list.length : list.where((i) => i.status == status).length})',
                            ),
                            selected: _status == status,
                            onSelected: (_) => setState(() => _status = status),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Text(
                      'Bu durumda ilanın yok.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.palette.muted),
                    ),
                  ),
                for (final item in shown) ...[
                  _MyItemCard(
                    item: item,
                    pendingClaims: pendingByItem[item.id] ?? 0,
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MyItemCard extends StatelessWidget {
  const _MyItemCard({required this.item, required this.pendingClaims});

  final Item item;
  final int pendingClaims;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    final reason = item.rejectionReason;

    return Card(
      child: InkWell(
        onTap: () => context.push(AppRoutes.itemDetail(item.id)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(
                  dimension: 72,
                  child: ItemPhotoImage(photo: item.coverPhoto),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusPill(status: item.status),
                        Text(
                          '${item.type.label} · ${item.location.name}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Açıldı: ${formatRelative(item.createdAt)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: p.muted,
                      ),
                    ),
                    if (item.status == ItemStatus.rejected &&
                        reason != null &&
                        reason.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Ret sebebi: $reason',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: p.lostText,
                        ),
                      ),
                    ],
                    if (pendingClaims > 0) ...[
                      const SizedBox(height: 8),
                      ActionChip(
                        avatar: const Icon(Icons.inbox_outlined, size: 18),
                        label: Text('$pendingClaims talep bekliyor'),
                        onPressed: () => context.push(AppRoutes.incomingClaims),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
