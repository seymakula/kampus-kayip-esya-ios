import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_colors.dart';
import '../../data/models/models.dart';
import '../../shared/utils/date_format.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/skeleton.dart';
import 'notification_links.dart';
import 'notification_permission.dart';
import 'notification_text.dart';
import 'notifications_provider.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);
    final notifier = ref.read(notificationsProvider.notifier);
    final unread = ref.watch(unreadNotificationCountProvider);
    final phoneOff =
        ref.watch(notificationPromptProvider) == NotificationPrompt.later;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bildirimler'),
        actions: [
          IconButton(
            tooltip: 'Tümünü okundu say',
            icon: const Icon(Icons.done_all),
            onPressed: unread == 0 ? null : notifier.markAllRead,
          ),
        ],
      ),
      body: AsyncValueView(
        value: notifications,
        loading: const RowsSkeleton(),
        onRetry: notifier.refresh,
        isEmpty: (list) => list.isEmpty,
        emptyIcon: Icons.notifications_none,
        emptyTitle: 'Bildirim yok',
        emptyMessage: 'İlanların onaylanınca, talep gelince ya da mesaj alınca burada görünür.',
        data: (list) => RefreshIndicator(
          onRefresh: notifier.refresh,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            // Üstte (gerekirse) izin satırı, altta (varsa) eski sayfalar.
            itemCount:
                list.length + (phoneOff ? 1 : 0) + (notifier.hasMore ? 1 : 0),
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              if (phoneOff && index == 0) return const _PhoneNotificationsOff();
              final i = index - (phoneOff ? 1 : 0);
              if (i == list.length) {
                return _LoadMore(
                  key: ValueKey(list.length),
                  load: notifier.loadMore,
                );
              }
              final n = list[i];
              return _NotificationTile(
                notification: n,
                onTap: () {
                  notifier.markRead(n);
                  final route = notificationRoute(n.linkUrl);
                  if (route != null) context.push(route);
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    final unread = !notification.isRead;

    return Material(
      // Okunmamışlar hafif renkli zeminde; renk tek başına anlam taşımasın
      // diye ayrıca nokta ve kalın yazı.
      color: unread ? p.pendingTint : Colors.transparent,
      child: ListTile(
        onTap: onTap,
        leading: Icon(notification.type.icon, color: p.ink),
        title: Text(
          notification.content,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        subtitle: Text(
          '${notification.type.title} · ${formatRelative(notification.createdAt)}',
          style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
        ),
        trailing: unread
            ? Semantics(
                label: 'Okunmadı',
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.accent,
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox.square(dimension: 10),
                ),
              )
            : null,
      ),
    );
  }
}

/// "Şimdi değil" denmişse: telefon bildirimlerini sonradan açma yolu.
class _PhoneNotificationsOff extends ConsumerWidget {
  const _PhoneNotificationsOff();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      leading: const Icon(Icons.notifications_off_outlined),
      title: const Text('Telefon bildirimleri kapalı'),
      subtitle: const Text('Yeni bildirimler yalnızca burada görünür.'),
      trailing: TextButton(
        onPressed: ref.read(notificationPromptProvider.notifier).accept,
        child: const Text('Aç'),
      ),
    );
  }
}

/// Listenin sonu: görünür olunca bir sonraki (daha eski) sayfa istenir.
class _LoadMore extends StatefulWidget {
  const _LoadMore({super.key, required this.load});

  /// Sonraki sayfayı ister; yüklenemezse `false`.
  final Future<bool> Function() load;

  @override
  State<_LoadMore> createState() => _LoadMoreState();
}

class _LoadMoreState extends State<_LoadMore> {
  var _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (_failed) setState(() => _failed = false);
    final ok = await widget.load();
    if (!ok && mounted) setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Center(
      child: _failed
          ? TextButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Eski bildirimler yüklenemedi. Tekrar dene'),
            )
          : const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
    ),
  );
}
