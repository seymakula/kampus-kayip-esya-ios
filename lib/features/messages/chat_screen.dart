import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers/chat_providers.dart';
import '../../app/router/app_routes.dart';
import '../../app/theme/app_colors.dart';
import '../../data/chat/chat_service.dart';
import '../../shared/widgets/async_value_view.dart';
import '../../shared/widgets/skeleton.dart';
import 'chat_controller.dart';
import 'conversations_provider.dart';
import 'widgets/message_bubble.dart';

/// Sohbet ekranı (`/claims/{id}/chat`; bildirim bağlantısı da buraya açar).
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.claimId, this.now});

  final int claimId;

  /// Gün ayraçları için "şimdi"; testlerde sabitlenir.
  final DateTime Function()? now;

  /// Web'deki `ChatMessage.MetinEnFazla`.
  static const maxLength = 1000;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
    _scroll.addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // Liste ters: en üst = en büyük kaydırma.
  void _maybeLoadMore() {
    final pos = _scroll.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      ref.read(chatControllerProvider(widget.claimId).notifier).loadMore();
    }
  }

  void _send() {
    final text = _text.text.trim();
    if (text.isEmpty || text.length > ChatScreen.maxLength) return;
    ref.read(chatControllerProvider(widget.claimId).notifier).send(text);
    _text.clear();
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatControllerProvider(widget.claimId));
    final conversation = ref
        .watch(conversationsProvider)
        .value
        ?.where((c) => c.claimId == widget.claimId)
        .firstOrNull;
    final status = ref.watch(chatStatusProvider).value;
    final theme = Theme.of(context);
    final p = context.palette;

    return Scaffold(
      appBar: AppBar(
        title: conversation == null
            ? const Text('Sohbet')
            : InkWell(
                onTap: () => context.push(
                  AppRoutes.itemDetail(conversation.claim.itemId),
                ),
                child: Column(
                  children: [
                    Text(conversation.counterpartName),
                    Text(
                      conversation.claim.itemTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: p.muted,
                      ),
                    ),
                  ],
                ),
              ),
      ),
      body: Column(
        children: [
          if (status != null && status != ChatStatus.connected)
            _ConnectionBanner(status: status),
          Expanded(
            child: AsyncValueView(
              value: chat,
              loading: const ChatSkeleton(),
              onRetry: () =>
                  ref.invalidate(chatControllerProvider(widget.claimId)),
              data: (state) => state.entries.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'Henüz mesaj yok. Teslim için buluşma yerini ve '
                          'saatini buradan konuşabilirsiniz.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: p.muted,
                          ),
                        ),
                      ),
                    )
                  : _MessageList(
                      state: state,
                      controller: _scroll,
                      now: (widget.now ?? DateTime.now)(),
                      onRetry: (e) => ref
                          .read(chatControllerProvider(widget.claimId).notifier)
                          .retry(e),
                    ),
            ),
          ),
          _Composer(controller: _text, enabled: chat.hasValue, onSend: _send),
        ],
      ),
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({
    required this.state,
    required this.controller,
    required this.now,
    required this.onRetry,
  });

  final ChatState state;
  final ScrollController controller;
  final DateTime now;
  final void Function(ChatEntry) onRetry;

  @override
  Widget build(BuildContext context) {
    // Ters liste: 0 = en yeni (altta).
    final entries = state.entries.reversed.toList();
    return ListView.builder(
      controller: controller,
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: entries.length + (state.hasMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == entries.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        final entry = entries[i];
        final day = _day(entry.sentAt);
        final olderDay = i + 1 < entries.length
            ? _day(entries[i + 1].sentAt)
            : null;
        final bubble = MessageBubble(
          key: ValueKey(entry.key),
          entry: entry,
          onRetry: () => onRetry(entry),
        );
        // En eski yüklenen mesajın üstünde, daha eskisi varsa ayraç
        // sonraki sayfayla birlikte gelir.
        if (day == olderDay || (olderDay == null && state.hasMore)) {
          return bubble;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DateSeparator(label: dayLabel(day, now)),
            bubble,
          ],
        );
      },
    );
  }

  static DateTime _day(DateTime t) {
    final l = t.toLocal();
    return DateTime(l.year, l.month, l.day);
  }
}

const _months = [
  'Oca',
  'Şub',
  'Mar',
  'Nis',
  'May',
  'Haz',
  'Tem',
  'Ağu',
  'Eyl',
  'Eki',
  'Kas',
  'Ara',
];

/// Sohbetteki gün ayracı yazısı.
String dayLabel(DateTime day, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Bugün';
  if (diff == 1) return 'Dün';
  final base = '${day.day} ${_months[day.month - 1]}';
  return day.year == now.year ? base : '$base ${day.year}';
}

class _ConnectionBanner extends StatelessWidget {
  const _ConnectionBanner({required this.status});

  final ChatStatus status;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = status == ChatStatus.disconnected
        ? 'Anlık bağlantı yok. Mesajlar gönderilirken yeniden denenecek.'
        : 'Bağlanıyor…';
    return Material(
      color: p.pendingTint,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(Icons.wifi_off_rounded, size: 18, color: p.pending),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, style: TextStyle(color: p.pending)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.enabled,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final length = controller.text.trim().length;
    final tooLong = length > ChatScreen.maxLength;
    final canSend = enabled && length > 0 && !tooLong;

    return Material(
      color: p.navBg,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: enabled,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Mesaj yaz',
                    isDense: true,
                    errorText: tooLong
                        ? 'En fazla ${ChatScreen.maxLength} karakter.'
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Gönder',
                onPressed: canSend ? onSend : null,
                icon: const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
