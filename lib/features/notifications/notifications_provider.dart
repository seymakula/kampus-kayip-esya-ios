import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers/auth_provider.dart';
import '../../app/providers/chat_providers.dart';
import '../../app/providers/core_providers.dart';
import '../../data/models/models.dart';
import 'background_check.dart';
import 'local_notifier.dart';

/// Uygulama açıkken bildirimler bu aralıkla kontrol edilir.
const notificationPollInterval = Duration(seconds: 30);

/// Bir kontrolde en fazla bu kadar yerel bildirim gösterilir.
const _maxLocalPerPoll = 3;

/// Kullanıcının bildirimleri, en yeni önce. Giriş yapılmamışsa boş.
///
/// Yeni bildirim iki yoldan gelir: [poll] (düzenli kontrol) ve [receive]
/// (SignalR "Notify" olayı). İkisinde de yalnızca daha önce görülmemiş,
/// okunmamış bildirimler için telefonda yerel bildirim gösterilir.
class NotificationsNotifier extends AsyncNotifier<List<AppNotification>> {
  /// Görülen en büyük bildirim numarası; bunun üstündekiler "yeni".
  /// İlk yüklemede eskiler için bildirim gösterilmesin diye tutulur.
  int? _lastSeenId;

  /// Sayfalama: yüklenen son sayfa ve sunucuda daha eski bildirim var mı.
  int _page = 1;
  bool _hasMore = false;
  bool _loadingMore = false;

  /// Listenin sonunda daha eski bildirim var mı (ekran altta yükleniyor
  /// satırı gösterir).
  bool get hasMore => _hasMore;

  @override
  Future<List<AppNotification>> build() async {
    final userId = ref.watch(authStateProvider.select((s) => s.user?.id));
    _lastSeenId = null;
    _page = 1;
    _hasMore = false;
    if (userId == null) return const [];
    final first = await ref
        .read(notificationRepositoryProvider)
        .getNotificationsPage(1);
    _hasMore = first.hasMore;
    _lastSeenId = _maxId(first.items);
    await _markSeen(first.items);
    return first.items;
  }

  /// Sonraki (daha eski) sayfayı listenin sonuna ekler. Yüklenemezse
  /// `false` döner; liste olduğu gibi kalır.
  Future<bool> loadMore() async {
    final list = state.value;
    if (!_hasMore || _loadingMore || list == null) return true;
    _loadingMore = true;
    try {
      final next = await ref
          .read(notificationRepositoryProvider)
          .getNotificationsPage(_page + 1);
      if (!ref.mounted) return true;
      final known = {for (final n in list) n.id};
      _page = next.page;
      _hasMore = next.hasMore && next.items.isNotEmpty;
      state = AsyncData([
        ...list,
        for (final n in next.items)
          if (!known.contains(n.id)) n,
      ]);
      return true;
    } catch (_) {
      return false;
    } finally {
      _loadingMore = false;
    }
  }

  /// Sunucuya sorar; yeni okunmamış bildirim varsa liste güncellenir ve
  /// yerel bildirim gösterilir. Ağ hatası sessizce geçilir.
  Future<void> poll() async {
    if (!ref.read(authStateProvider).isLoggedIn) return;
    final PagedResult<AppNotification> page;
    try {
      page = await ref
          .read(notificationRepositoryProvider)
          .getNotificationsPage(1);
    } catch (_) {
      return;
    }
    if (!ref.mounted) return;
    final first = page.items;
    if (_page == 1) _hasMore = page.hasMore;
    final previous = state.value ?? const <AppNotification>[];
    final last = _lastSeenId;
    // Uygulama arka plandayken telefonda gösterilenler tekrar gösterilmez.
    final shownInBackground = await _seenOnPhone();
    if (!ref.mounted) return;
    final fresh = last == null
        ? const <AppNotification>[]
        : [
            for (final n in first)
              if (_isNew(n, previous) &&
                  !(shownInBackground?.covers(n) ?? false))
                n,
          ];
    _lastSeenId = max(last ?? 0, _maxId(first));
    // İlk sayfa yenilenir; aşağı kaydırılıp yüklenmiş eski sayfalar kalır.
    final ids = {for (final n in first) n.id};
    final list = [
      ...first,
      if (_page > 1)
        for (final n in previous)
          if (!ids.contains(n.id)) n,
    ];
    state = AsyncData(list);
    await _markSeen(first);
    await _notify(fresh, list);
  }

  /// SignalR "Notify" olayıyla anlık gelen bildirim.
  /// Hafta 7 (Şeyma): hub bağlantısı `Notify` aldığında bunu çağırır.
  Future<void> receive(AppNotification notification) async {
    final list = state.value ?? const <AppNotification>[];
    final known = list.any((n) => n.id == notification.id);
    final isNew = _isNew(notification, list);
    if (known && !isNew) return;
    _lastSeenId = max(_lastSeenId ?? 0, notification.id);
    final updated = [
      notification,
      for (final n in list)
        if (n.id != notification.id) n,
    ];
    state = AsyncData(updated);
    await _markSeen([notification]);
    if (isNew) await _notify([notification], updated);
  }

  /// Sunucu aynı sohbetin okunmamış mesajlarını tek bildirimde toplar:
  /// numara aynı kalır, metin ve `createdAt` yenilenir. Bu yüzden bilinen
  /// bir bildirim daha yeni tarihle gelirse o da "yeni" sayılır.
  bool _isNew(AppNotification n, List<AppNotification> known) {
    if (n.isRead) return false;
    for (final old in known) {
      if (old.id == n.id) return n.createdAt.isAfter(old.createdAt);
    }
    return n.id > (_lastSeenId ?? 0);
  }

  Future<void> markRead(AppNotification notification) async {
    if (notification.isRead) return;
    _replace(notification.id, (n) => n.copyWith(isRead: true));
    try {
      await ref.read(notificationRepositoryProvider).markRead(notification.id);
    } catch (_) {
      // Sunucu kaydedemediyse gerçek durumu yeniden al.
      await refresh();
    }
  }

  Future<void> markAllRead() async {
    final list = state.value;
    if (list == null) return;
    state = AsyncData([for (final n in list) n.copyWith(isRead: true)]);
    try {
      await ref.read(notificationRepositoryProvider).markAllRead();
    } catch (_) {
      await refresh();
    }
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } catch (_) {}
  }

  void _replace(int id, AppNotification Function(AppNotification) change) {
    final list = state.value;
    if (list == null) return;
    state = AsyncData([for (final n in list) n.id == id ? change(n) : n]);
  }

  Future<void> _notify(
    Iterable<AppNotification> fresh,
    List<AppNotification> all,
  ) async {
    // Ekranda açık olan sohbetin mesajı için telefonda ayrıca bildirim yok.
    final open = ref.read(chatServiceProvider).activeClaimId;
    if (open != null) {
      fresh = [
        for (final n in fresh)
          if (n.linkUrl != '/claims/$open/chat') n,
      ];
    }
    if (fresh.isEmpty) return;
    final unread = all.where((n) => !n.isRead).length;
    final local = ref.read(localNotifierProvider);
    // En eskiden yeniye; çok sayıda birikmişse yalnızca en yeniler.
    for (final n in fresh.take(_maxLocalPerPoll).toList().reversed) {
      await local.show(n, badge: unread);
    }
  }

  /// Arka plan görevinin en son gösterdiği; diğer isolate yazmış olabilir.
  Future<SeenNotifications?> _seenOnPhone() async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs == null) return null;
    try {
      await prefs.reload();
    } catch (_) {}
    return SeenNotifications.read(prefs);
  }

  Future<void> _markSeen(List<AppNotification> list) async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) await SeenNotifications.markSeen(prefs, list);
  }

  static int _maxId(List<AppNotification> list) =>
      list.fold(0, (m, n) => max(m, n.id));
}

/// Otomatik yeniden deneme yok: [poll] zaten düzenli olarak yeniden sorar.
final notificationsProvider =
    AsyncNotifierProvider<NotificationsNotifier, List<AppNotification>>(
      NotificationsNotifier.new,
      retry: (_, _) => null,
    );

/// Zil rozetindeki sayı.
final unreadNotificationCountProvider = Provider<int>(
  (ref) =>
      ref.watch(notificationsProvider).value?.where((n) => !n.isRead).length ??
      0,
);
