import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../data/models/models.dart';
import '../../../shared/utils/date_format.dart';
import '../../../shared/widgets/item_photo_image.dart';
import '../../../shared/widgets/tag_badge.dart';
import '../item_detail_provider.dart';

/// Detayın altında "Bu eşyaya benzeyen ilanlar": yatay kaydırılan küçük
/// kartlar. Benzer ilan yoksa (ya da yüklenemezse) şerit hiç görünmez.
class MatchesStrip extends ConsumerWidget {
  const MatchesStrip({super.key, required this.itemId});

  final int itemId;

  static const _cardWidth = 168.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matches = ref.watch(itemMatchesProvider(itemId)).value;
    if (matches == null || matches.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 40, indent: 16, endIndent: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Bu eşyaya benzeyen ilanlar',
            style: theme.textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 196,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: matches.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) => SizedBox(
              width: _cardWidth,
              child: _MatchCard(item: matches[i]),
            ),
          ),
        ),
      ],
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    final cover = item.coverPhoto;

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () => context.push(AppRoutes.itemDetail(item.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (cover != null)
                    ColoredBox(
                      color: p.surface2,
                      child: ItemPhotoImage(photo: cover),
                    )
                  else
                    ColoredBox(
                      color: typeTint(p, item.type),
                      child: Center(
                        child: PlaceholderTag(
                          type: item.type,
                          icon: categoryIcon(item.category.icon),
                          width: 64,
                        ),
                      ),
                    ),
                  Positioned(
                    left: 8,
                    top: 8,
                    child: ItemTypeBadge(
                      type: item.type,
                      hole: cover != null ? p.surface2 : typeTint(p, item.type),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: theme.textTheme.titleSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.location.building} · '
                    '${formatRelative(item.eventDate)}',
                    style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
