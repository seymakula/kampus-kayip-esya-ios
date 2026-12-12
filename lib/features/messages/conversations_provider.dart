import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers/auth_provider.dart';
import '../../app/providers/chat_providers.dart';
import '../../app/providers/core_providers.dart';
import '../../data/models/models.dart';

/// Mesajlar listesindeki bir sohbet: onaylı bir talep ve karşı taraf.
@immutable
class Conversation {
  const Conversation({
    required this.claim,
    required this.counterpartName,
    this.lastMessage,
    this.hasUnread = false,
  });

  final Claim claim;

  /// Talebi ben gönderdiysem ilan sahibi (büro ilanında "Kayıp Eşya
  /// Bürosu"), ilan benimse talep eden ("Ad S.").
  final String counterpartName;
  final Message? lastMessage;
  final bool hasUnread;

  int get claimId => claim.id;

  DateTime get lastActivity =>
      lastMessage?.sentAt ?? claim.decidedAt ?? claim.createdAt;

  Conversation copyWith({Message? lastMessage, bool? hasUnread}) =>
      Conversation(
        claim: claim,
        counterpartName: counterpartName,
        lastMessage: lastMessage ?? this.lastMessage,
        hasUnread: hasUnread ?? this.hasUnread,
      );
}

/// Sohbetler: gönderdiğim ve ilanlarıma gelen **onaylı** talepler; en son
/// konuşulan önce. Web'de sohbet listesi ucu olmadığı için mevcut uçlardan
/// derlenir: talepler + her sohbetin son mesajı + okunmamış mesaj
/// bildirimleri. Anlık mesaj ve bildirim gelince liste kendini günceller.
class ConversationsNotifier extends AsyncNotifier<List<Conversation>> {
  static const officeName = 'Kayıp Eşya Bürosu';

  @override
  Future<List<Conversation>> build() async {
    ref.watch(authStateProvider.select((s) => s.user?.id));
    ref.listen(chatMessagesProvider, (_, next) {
      if (next case AsyncData(:final value)) _onMessage(value);
    });
    ref.listen(chatNotificationsProvider, (_, next) {
      if (next case AsyncData(:final value)) _onNotification(value);
    });

    final claimRepo = ref.watch(claimRepositoryProvider);
    final messages = ref.watch(messageRepositoryProvider);
    final lists = await Future.wait([
      claimRepo.getMyClaims(),
      claimRepo.getIncomingClaims(),
    ]);
    final approved = <int, Claim>{
      for (final c in [...lists[0], ...lists[1]])
        if (c.status == ClaimStatus.approved) c.id: c,
    };
    Set<int> unread;
    try {
      unread = await messages.getUnreadConversationIds();
    } catch (_) {
      unread = const {}; // Okunmamış bilgisi olmadan da liste gösterilir.
    }

    final conversations = await Future.wait(
      approved.values.map(
        (claim) async => Conversation(
          claim: claim,
          counterpartName: await _counterpart(claim),
          lastMessage: await _lastMessage(claim.id),
          hasUnread: unread.contains(claim.id),
        ),
      ),
    );
    return _sorted(conversations);
  }

  Future<String> _counterpart(Claim claim) async {
    if (!claim.isMine) return claim.claimantName;
    try {
      final item = await ref.read(itemRepositoryProvider).getItem(claim.itemId);
      if (item.isAtOffice) return officeName;
      return item.ownerName ?? 'İlan sahibi';
    } catch (_) {
      return 'İlan sahibi';
    }
  }

  Future<Message?> _lastMessage(int claimId) async {
    try {
      final last = await ref
          .read(messageRepositoryProvider)
          .getHistory(claimId, take: 1);
      return last.lastOrNull;
    } catch (_) {
      return null;
    }
  }

  static List<Conversation> _sorted(List<Conversation> list) =>
      [...list]..sort((a, b) => b.lastActivity.compareTo(a.lastActivity));

  bool _isOpen(int claimId) =>
      ref.read(chatServiceProvider).activeClaimId == claimId;

  void _onMessage(Message message) {
    final list = state.value;
    if (list == null) return;
    final i = list.indexWhere((c) => c.claimId == message.claimId);
    if (i < 0) {
      ref.invalidateSelf(); // Yeni onaylanan sohbet.
      return;
    }
    final mine = message.senderId == ref.read(authStateProvider).user?.id;
    final updated = [...list];
    updated[i] = list[i].copyWith(
      lastMessage: message,
      hasUnread: mine || _isOpen(message.claimId) ? false : true,
    );
    state = AsyncData(_sorted(updated));
  }

  Future<void> _onNotification(AppNotification n) async {
    if (n.type == NotificationType.claimApproved) {
      ref.invalidateSelf(); // Talebim onaylandı: yeni sohbet.
      return;
    }
    final claimId = n.chatClaimId;
    if (n.type != NotificationType.messageReceived || claimId == null) return;
    final list = state.value;
    if (list == null) return;
    if (!list.any((c) => c.claimId == claimId)) {
      ref.invalidateSelf();
      return;
    }
    if (_isOpen(claimId)) return;
    // Katılmadığımız sohbetin mesajı hub'dan gelmez; son mesajı çek.
    final last = await _lastMessage(claimId);
    final current = state.value;
    if (current == null || !ref.mounted) return;
    state = AsyncData(
      _sorted([
        for (final c in current)
          c.claimId == claimId
              ? c.copyWith(lastMessage: last, hasUnread: true)
              : c,
      ]),
    );
  }

  /// Sohbet açılınca okunmamış işareti kalkar.
  void markRead(int claimId) {
    final list = state.value;
    if (list == null) return;
    state = AsyncData([
      for (final c in list)
        c.claimId == claimId ? c.copyWith(hasUnread: false) : c,
    ]);
  }
}

final conversationsProvider =
    AsyncNotifierProvider<ConversationsNotifier, List<Conversation>>(
      ConversationsNotifier.new,
    );

/// Mesajlar sekmesi rozeti: okunmamış mesajı olan sohbet sayısı.
final unreadConversationCountProvider = Provider<int>(
  (ref) =>
      ref
          .watch(conversationsProvider)
          .value
          ?.where((c) => c.hasUnread)
          .length ??
      0,
);
