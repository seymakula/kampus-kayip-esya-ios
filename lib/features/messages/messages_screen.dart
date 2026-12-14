import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers/auth_provider.dart';
import '../../app/router/app_routes.dart';
import '../../app/theme/app_colors.dart';
import '../../shared/utils/date_format.dart';
import '../../shared/utils/names.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/skeleton.dart';
import 'conversations_provider.dart';

/// Mesajlar sekmesi: onaylı taleplerin sohbetleri.
class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversations = ref.watch(conversationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Mesajlar')),
      body: AsyncValueView(
        value: conversations,
        loading: const RowsSkeleton(),
        onRetry: () => ref.invalidate(conversationsProvider),
        isEmpty: (list) => list.isEmpty,
        emptyIcon: Icons.forum_outlined,
        emptyTitle: 'Henüz sohbet yok',
        emptyMessage:
            'Talebin onaylanınca ya da ilanına gelen talebi onaylayınca '
            'karşı tarafla buradan mesajlaşırsın.',
        data: (list) => RefreshIndicator(
          onRefresh: () async {
            try {
              ref.invalidate(conversationsProvider);
              await ref.read(conversationsProvider.future);
            } catch (_) {}
          },
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: list.length,
            separatorBuilder: (_, _) => const Divider(height: 1, indent: 76),
            itemBuilder: (context, i) => _ConversationTile(
              conversation: list[i],
              myId: ref.watch(authStateProvider.select((s) => s.user?.id)),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({required this.conversation, required this.myId});

  final Conversation conversation;
  final String? myId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    final c = conversation;
    final last = c.lastMessage;
    final preview = last == null
        ? 'Henüz mesaj yok. İlk mesajı sen yaz.'
        : '${last.senderId == myId ? 'Sen: ' : ''}${last.text}';
    final unread = c.hasUnread;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      onTap: () => context.push(AppRoutes.chat(c.claimId)),
      leading: CircleAvatar(
        radius: 24,
        backgroundColor: p.surface2,
        foregroundColor: p.ink,
        child: Text(initials(c.counterpartName)),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              c.counterpartName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: unread ? FontWeight.w700 : null,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatRelative(c.lastActivity),
            style: theme.textTheme.bodySmall?.copyWith(
              color: unread ? p.accentText : p.muted,
            ),
          ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            c.claim.itemTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: unread ? p.ink : p.muted,
                    fontWeight: unread ? FontWeight.w600 : null,
                  ),
                ),
              ),
              if (unread)
                Semantics(
                  label: 'Okunmamış mesaj',
                  child: Container(
                    margin: const EdgeInsets.only(left: 8),
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: p.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
