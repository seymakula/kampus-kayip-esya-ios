import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_routes.dart';
import '../../app/theme/app_colors.dart';
import '../../data/models/models.dart';
import '../../shared/widgets/tag_badge.dart';
import 'claim_providers.dart';
import 'claim_sheet.dart';

/// İlan detayının altındaki talep alanı. Yalnızca başkasının yayındaki
/// ilanında gösterilir (kendi ilanında ve kapalı ilanda yok).
///
/// - Bulunan ilan: "Bu benim" → doğrulama sorusu sayfası. Talep zaten
///   varsa düğme yerine talebin durumu ve "Taleplerim".
/// - Kayıp ilan: "Ben buldum" pasif; web'de de henüz yok ("Yakında").
class ClaimBar extends ConsumerWidget {
  const ClaimBar({super.key, required this.item});

  final Item item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: item.type == ItemType.found
            ? _FoundClaim(item: item)
            : const _LostClaim(),
      ),
    );
  }
}

class _FoundClaim extends ConsumerWidget {
  const _FoundClaim({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myClaim = ref.watch(myClaimForItemProvider(item.id));

    // Talep listesi alınamazsa düğme yine açık: sunucu mükerrer talebi 409
    // ile reddeder, sayfa da bunu söyler.
    if (myClaim case AsyncData(value: final claim?)) {
      return _ExistingClaim(claim: claim);
    }
    return FilledButton.icon(
      icon: const Icon(Icons.front_hand_outlined),
      label: Text(ClaimKind.owner.label),
      onPressed: myClaim.isLoading ? null : () => _open(context, ref),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final claim = await showClaimSheet(context, item);
    if (claim == null || !context.mounted) return;
    ref.invalidate(myClaimsProvider);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.check_circle_outline),
        title: const Text('Talebiniz iletildi'),
        content: const Text(
          'İlanı açan kişi cevabını inceleyip yanıtlayacak. Durumu '
          'Taleplerim\'den takip edebilirsin.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tamam'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              context.push(AppRoutes.myClaims);
            },
            child: const Text('Taleplerim'),
          ),
        ],
      ),
    );
  }
}

class _ExistingClaim extends StatelessWidget {
  const _ExistingClaim({required this.claim});

  final Claim claim;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ClaimStatusPill(status: claim.status),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Bu eşya için talebin var',
                style: theme.textTheme.titleSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (claim.status == ClaimStatus.approved)
          FilledButton.icon(
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Mesajlaş'),
            onPressed: () => context.push(AppRoutes.chat(claim.id)),
          )
        else
          OutlinedButton.icon(
            icon: const Icon(Icons.assignment_outlined),
            label: const Text('Taleplerim'),
            onPressed: () => context.push(AppRoutes.myClaims),
          ),
      ],
    );
  }
}

class _LostClaim extends StatelessWidget {
  const _LostClaim();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          icon: const Icon(Icons.volunteer_activism_outlined),
          label: Text(ClaimKind.finder.label),
          onPressed: null,
        ),
        const SizedBox(height: 6),
        Text(
          'Yakında: bulduğunu buradan bildirip ilan sahibiyle '
          'uygulama içinden yazışacaksın.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: p.muted),
        ),
      ],
    );
  }
}
