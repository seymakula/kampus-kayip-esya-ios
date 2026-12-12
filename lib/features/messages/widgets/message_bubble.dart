import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../chat_controller.dart';

/// Kendi mesajın sağda (turuncu), karşı tarafınki solda. Altında saat;
/// gönderiliyorsa soluk ve "Gönderiliyor…", gönderilemediyse "Tekrar dene".
class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.entry, this.onRetry});

  final ChatEntry entry;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    final mine = entry.mine;
    final local = entry.sentAt.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final time = '${two(local.hour)}:${two(local.minute)}';

    final (meta, metaColor) = switch (entry.state) {
      SendState.sent => (time, p.muted),
      SendState.sending => ('Gönderiliyor…', p.muted),
      SendState.failed => ('Gönderilemedi · Tekrar dene', p.lostText),
    };

    final bubble = Opacity(
      opacity: entry.state == SendState.sending ? 0.6 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: mine ? p.accent : p.surface2,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text(
            entry.text,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: mine ? p.onAccent : p.ink,
            ),
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.78,
            ),
            child: bubble,
          ),
          const SizedBox(height: 2),
          GestureDetector(
            onTap: entry.state == SendState.failed ? onRetry : null,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                meta,
                style: theme.textTheme.bodySmall?.copyWith(color: metaColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Gün ayracı: "Bugün", "Dün", "12 Ara 2026".
class DateSeparator extends StatelessWidget {
  const DateSeparator({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: p.surface2,
            shape: const StadiumBorder(),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: p.muted),
            ),
          ),
        ),
      ),
    );
  }
}
