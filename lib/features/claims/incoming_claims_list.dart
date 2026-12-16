import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers/core_providers.dart';
import '../../app/router/app_routes.dart';
import '../../app/theme/app_colors.dart';
import '../../data/api/app_exception.dart';
import '../../data/models/models.dart';
import '../../shared/utils/date_format.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/skeleton.dart';
import '../../shared/widgets/tag_badge.dart';
import 'claim_providers.dart';

/// İlanlarıma gelen talepler. İlan sahibi doğrulama cevabına bakıp talebi
/// onaylar ya da reddeder. Talep edenin yalnızca kısaltılmış adı görünür.
class IncomingClaimsList extends ConsumerStatefulWidget {
  const IncomingClaimsList({super.key});

  @override
  ConsumerState<IncomingClaimsList> createState() => _IncomingClaimsListState();
}

class _IncomingClaimsListState extends ConsumerState<IncomingClaimsList> {
  /// Kararı gönderilmekte olan talepler; düğmeleri kilitli.
  final _busy = <int>{};

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _decide(Claim claim, {required bool approve}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(approve ? 'Talep onaylansın mı?' : 'Talep reddedilsin mi?'),
        content: Text(
          approve
              ? '${claim.claimantName} bu eşyanın sahibi olarak kabul edilecek. '
                    'Bu ilana gelen diğer bekleyen talepler reddedilecek.'
              : '${claim.claimantName} talebinin reddedildiğini görecek.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(approve ? 'Onayla' : 'Reddet'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy.add(claim.id));
    final repo = ref.read(claimRepositoryProvider);
    try {
      if (approve) {
        await repo.approveClaim(claim.id);
      } else {
        await repo.rejectClaim(claim.id);
      }
      if (mounted) _message(approve ? 'Talep onaylandı.' : 'Talep reddedildi.');
    } on AppException catch (e) {
      // 409: başka bir cihazdan karar verilmiş olabilir; liste yenilenir.
      if (mounted) _message(e.message);
    } finally {
      ref.invalidate(incomingClaimsProvider);
      if (mounted) setState(() => _busy.remove(claim.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final claims = ref.watch(incomingClaimsProvider);
    return AsyncValueView(
      value: claims,
      loading: const CompactCardsSkeleton(),
      onRetry: () => ref.invalidate(incomingClaimsProvider),
      isEmpty: (list) => list.isEmpty,
      emptyIcon: Icons.inbox_outlined,
      emptyTitle: 'Gelen talep yok',
      emptyMessage: 'Bulduğun bir eşya için biri "Bu benim" dediğinde talep burada görünür.',
      data: (list) => RefreshIndicator(
        onRefresh: () async {
          try {
            ref.invalidate(incomingClaimsProvider);
            await ref.read(incomingClaimsProvider.future);
          } catch (_) {}
        },
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            final claim = list[i];
            return _IncomingClaimCard(
              claim: claim,
              busy: _busy.contains(claim.id),
              onApprove: () => _decide(claim, approve: true),
              onReject: () => _decide(claim, approve: false),
            );
          },
        ),
      ),
    );
  }
}

class _IncomingClaimCard extends StatelessWidget {
  const _IncomingClaimCard({
    required this.claim,
    required this.busy,
    required this.onApprove,
    required this.onReject,
  });

  final Claim claim;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    final question = claim.verificationQuestion;
    final note = claim.message;
    final decided = claim.decidedAt;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => context.push(AppRoutes.itemDetail(claim.itemId)),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      claim.itemTitle,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ClaimStatusPill(status: claim.status),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${claim.claimantName} · ${formatRelative(claim.createdAt)}',
              style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
            ),
            const SizedBox(height: 10),
            _Answer(
              question: question == null || question.isEmpty
                  ? 'Eşyayı tarif etmesi istendi'
                  : question,
              answer: claim.verificationAnswer,
            ),
            if (note != null && note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Not: $note',
                style: theme.textTheme.bodyMedium?.copyWith(color: p.muted),
              ),
            ],
            if (claim.canDecide) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: busy ? null : onReject,
                      child: const Text('Reddet'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: busy ? null : onApprove,
                      child: busy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                              ),
                            )
                          : const Text('Onayla'),
                    ),
                  ),
                ],
              ),
            ] else if (decided != null) ...[
              const SizedBox(height: 8),
              Text(
                '${claim.status.label}: ${formatDateTime(decided)}',
                style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
              ),
              if (claim.status == ClaimStatus.approved) ...[
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: const Text('Mesajlaş'),
                  onPressed: () => context.push(AppRoutes.chat(claim.id)),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Doğrulama sorusu ve talep edenin cevabı, yan yana karşılaştırılsın diye
/// çerçeveli kutuda.
class _Answer extends StatelessWidget {
  const _Answer({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              question,
              style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
            ),
            const SizedBox(height: 4),
            Text('CEVAP', style: theme.textTheme.labelSmall),
            Text(answer, style: theme.textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}
