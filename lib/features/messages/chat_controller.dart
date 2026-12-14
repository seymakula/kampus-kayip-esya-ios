import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers/auth_provider.dart';
import '../../app/providers/chat_providers.dart';
import '../../app/providers/connectivity_provider.dart';
import '../../data/api/app_exception.dart';
import '../../data/chat/chat_service.dart';
import '../../data/models/models.dart';
import '../../data/repositories/message_repository.dart';
import 'conversations_provider.dart';

enum SendState { sent, sending, failed }

/// Sohbetteki bir satır: sunucudan gelen mesaj ya da henüz onaylanmamış
/// (iyimser) gönderim.
@immutable
class ChatEntry {
  const ChatEntry({
    required this.key,
    required this.text,
    required this.sentAt,
    required this.mine,
    this.message,
    this.state = SendState.sent,
    this.error,
  });

  factory ChatEntry.of(Message m, {required bool mine}) => ChatEntry(
    key: m.id,
    text: m.text,
    sentAt: m.sentAt,
    mine: mine,
    message: m,
  );

  /// Mesaj id'si; iyimser gönderimde negatif geçici sayı.
  final int key;
  final String text;
  final DateTime sentAt;
  final bool mine;
  final Message? message;
  final SendState state;

  /// Gönderilemediyse nedeni.
  final String? error;

  ChatEntry copyWith({SendState? state, String? error}) => ChatEntry(
    key: key,
    text: text,
    sentAt: sentAt,
    mine: mine,
    message: message,
    state: state ?? this.state,
    error: error,
  );
}

@immutable
class ChatState {
  const ChatState({
    required this.entries,
    required this.hasMore,
    this.loadingMore = false,
  });

  /// Eskiden yeniye.
  final List<ChatEntry> entries;

  /// Daha eski mesaj var mı (yukarı kaydırınca yüklenir).
  final bool hasMore;
  final bool loadingMore;

  ChatState copyWith({
    List<ChatEntry>? entries,
    bool? hasMore,
    bool? loadingMore,
  }) => ChatState(
    entries: entries ?? this.entries,
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore ?? this.loadingMore,
  );
}

/// Tek sohbet: önce son 30 mesaj (REST), sonra hub'da sohbete katılma;
/// anlık mesajlar akıştan eklenir. Gönderim iyimser: mesaj hemen
/// "gönderiliyor" olarak görünür, sunucudan dönünce normale geçer.
class ChatController extends AsyncNotifier<ChatState> {
  ChatController(this.claimId);

  final int claimId;
  final _early = <Message>[];
  var _tempKey = 0;

  MessageRepository get _repo => ref.read(messageRepositoryProvider);
  String? get _me => ref.read(authStateProvider).user?.id;

  @override
  Future<ChatState> build() async {
    final service = ref.watch(chatServiceProvider);
    // Geçmiş yüklenirken gelen mesajlar kaybolmasın.
    ref.listen(chatMessagesProvider, (_, next) {
      if (next case AsyncData(:final value) when value.claimId == claimId) {
        state.hasValue ? _onIncoming(value) : _early.add(value);
      }
    });
    ref.onDispose(() => service.leaveClaim(claimId));
    // Bağlantı yokken yazılan mesajlar hub'dan tekrar gelmez; geçmişten alınır.
    ref.listen(chatStatusProvider, (previous, next) {
      if (previous?.value != null &&
          previous?.value != ChatStatus.connected &&
          next.value == ChatStatus.connected) {
        _catchUp();
      }
    });
    ref.listen(onlineProvider, (previous, next) {
      if (previous?.value == false && next.value == true) {
        state.hasValue ? _catchUp() : ref.invalidateSelf();
      }
    });

    final history = await _repo.getHistory(claimId);

    // Katılınca sunucu sohbeti okundu sayar; ayrıca REST ile de (rehber).
    unawaited(
      service.joinClaim(claimId).catchError((Object e) {
        debugPrint('JoinClaim: $e');
      }),
    );
    unawaited(_markRead());

    final me = _me;
    final entries = [
      for (final m in history) ChatEntry.of(m, mine: m.senderId == me),
    ];
    for (final m in _early) {
      if (!entries.any((e) => e.key == m.id)) {
        entries.add(ChatEntry.of(m, mine: m.senderId == me));
      }
    }
    _early.clear();
    return ChatState(
      entries: entries,
      hasMore: history.length >= MessageRepository.pageSize,
    );
  }

  Future<void> _markRead() async {
    try {
      await _repo.markRead(claimId);
    } catch (e) {
      debugPrint('Okundu işaretlenemedi: $e');
    }
    if (ref.mounted && ref.exists(conversationsProvider)) {
      ref.read(conversationsProvider.notifier).markRead(claimId);
    }
  }

  /// Son mesajları yeniden ister, eksik olanları ekler. Gönderilemeyen
  /// mesajlar listede kalır.
  Future<void> _catchUp() async {
    if (!state.hasValue) return;
    try {
      final latest = await _repo.getHistory(claimId);
      if (!ref.mounted) return;
      final before = state.requireValue;
      // Bir sayfadan çok mesaj kaçtıysa arada boşluk kalmasın: son sayfadan
      // başlanır, eskiler yukarı kaydırınca yüklenir.
      if (latest.length >= MessageRepository.pageSize &&
          !latest.any((m) => before.entries.any((e) => e.key == m.id))) {
        state = AsyncData(
          ChatState(
            entries: before.entries.where((e) => e.message == null).toList(),
            hasMore: true,
          ),
        );
      }
      for (final m in latest) {
        _onIncoming(m);
      }
      final merged = state.requireValue;
      state = AsyncData(
        merged.copyWith(
          entries: [
            ...merged.entries.where((e) => e.message != null).toList()
              ..sort((a, b) => a.sentAt.compareTo(b.sentAt)),
            ...merged.entries.where((e) => e.message == null),
          ],
        ),
      );
    } catch (e) {
      debugPrint('Eksik mesajlar alınamadı: $e');
    }
  }

  void _onIncoming(Message m) {
    final current = state.value;
    if (current == null || current.entries.any((e) => e.key == m.id)) return;
    final mine = m.senderId == _me;
    final entries = [...current.entries];
    // Kendi mesajım döndüyse bekleyen iyimser satırın yerine geçer.
    final pending = mine
        ? entries.indexWhere(
            (e) => e.mine && e.state != SendState.sent && e.text == m.text,
          )
        : -1;
    if (pending >= 0) {
      entries[pending] = ChatEntry.of(m, mine: true);
    } else {
      entries.add(ChatEntry.of(m, mine: mine));
      if (!mine) unawaited(_markRead());
    }
    state = AsyncData(current.copyWith(entries: entries));
  }

  /// Yukarı kaydırınca daha eski 30 mesaj.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    final oldest = current.entries.where((e) => e.message != null).firstOrNull;
    if (oldest == null) return;
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final older = await _repo.getHistory(claimId, before: oldest.sentAt);
      final me = _me;
      final now = state.value ?? current;
      state = AsyncData(
        now.copyWith(
          entries: [
            for (final m in older)
              if (!now.entries.any((e) => e.key == m.id))
                ChatEntry.of(m, mine: m.senderId == me),
            ...now.entries,
          ],
          hasMore: older.length >= MessageRepository.pageSize,
          loadingMore: false,
        ),
      );
    } catch (_) {
      // Bir sonraki kaydırmada yeniden denenir.
      final now = state.value ?? current;
      state = AsyncData(now.copyWith(loadingMore: false));
    }
  }

  /// İyimser gönderim. Metin kırpılır; boşsa gönderilmez.
  Future<void> send(String text) async {
    final trimmed = text.trim();
    final current = state.value;
    if (trimmed.isEmpty || current == null) return;
    final entry = ChatEntry(
      key: --_tempKey,
      text: trimmed,
      sentAt: DateTime.now().toUtc(),
      mine: true,
      state: SendState.sending,
    );
    state = AsyncData(current.copyWith(entries: [...current.entries, entry]));
    await _deliver(entry);
  }

  /// Gönderilemeyen mesajı yeniden dener.
  Future<void> retry(ChatEntry entry) async {
    _replace(entry.key, (e) => e.copyWith(state: SendState.sending));
    await _deliver(entry);
  }

  Future<void> _deliver(ChatEntry entry) async {
    try {
      await ref.read(chatServiceProvider).send(claimId, entry.text);
    } on AppException catch (e) {
      if (ref.mounted) {
        _replace(
          entry.key,
          (x) => x.copyWith(state: SendState.failed, error: e.message),
        );
      }
    }
  }

  void _replace(int key, ChatEntry Function(ChatEntry) change) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        entries: [
          for (final e in current.entries) e.key == key ? change(e) : e,
        ],
      ),
    );
  }
}

final chatControllerProvider = AsyncNotifierProvider.autoDispose
    .family<ChatController, ChatState, int>(ChatController.new);
