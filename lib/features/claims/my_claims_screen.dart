import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_routes.dart';
import '../../app/theme/app_colors.dart';
import '../../data/models/models.dart';
import '../../shared/utils/date_format.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/skeleton.dart';
import '../../shared/widgets/tag_badge.dart';
import 'claim_providers.dart';

/// Gönderilen talepler: ilan, durum ve verilen cevap. Talepler ekranının
/// ([ClaimsScreen]) "Taleplerim" sekmesi.
class MyClaimsList extends ConsumerWidget {
  const MyClaimsList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claims = ref.watch(myClaimsProvider);
    return AsyncValueView(
      value: claims,
      loading: const CompactCardsSkeleton(),
      onRetry: () => ref.invalidate(myClaimsProvider),
      isEmpty: (list) => list.isEmpty,
      emptyIcon: Icons.assignment_outlined,
      emptyTitle: 'Henüz talebin yok',
      emptyMessage:
          'Bulunan bir ilanda "Bu benim" dediğinde talebin burada görünür.',
      data: (list) => RefreshIndicator(
        onRefresh: () => ref.refresh(myClaimsProvider.future),
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, i) => _ClaimCard(claim: list[i]),
        ),
      ),
    );
  }
}

class _ClaimCard extends StatelessWidget {
  const _ClaimCard({required this.claim});

  final Claim claim;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    final cover = claim.itemCoverPhotoUrl;

    return Card(
      child: InkWell(
        onTap: () => context.push(AppRoutes.itemDetail(claim.itemId)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox.square(
                  dimension: 64,
                  child: ColoredBox(
                    color: p.surface2,
                    child: cover == null
                        ? Icon(Icons.image_outlined, color: p.muted)
                        : cover.startsWith('assets/')
                        ? Image.asset(cover, fit: BoxFit.cover)
                        : CachedNetworkImage(
                            imageUrl: cover,
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) => Icon(
                              Icons.broken_image_outlined,
                              color: p.muted,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      claim.itemTitle,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        ClaimStatusPill(status: claim.status),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            formatRelative(claim.createdAt),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: p.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (claim.verificationAnswer.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Cevabın: ${claim.verificationAnswer}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: p.muted,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (claim.status == ClaimStatus.approved) ...[
                      const SizedBox(height: 8),
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.chat_bubble_outline, size: 18),
                        label: const Text('Mesajlaş'),
                        onPressed: () => context.push(AppRoutes.chat(claim.id)),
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
