import '../models/models.dart';

/// Bildirimler. Ekranlar yalnızca bu arayüzü bilir; mock ve API arasında
/// geçiş `notificationRepositoryProvider` içinde.
abstract class NotificationRepository {
  /// Sayfa başına bildirim; web API en fazla 50 verir.
  static const pageSize = 50;

  /// `GET /api/notifications`: ilk sayfa, en yeni önce.
  Future<List<AppNotification>> getNotifications();

  /// `GET /api/notifications?page=N`: eski bildirimler için sonraki sayfalar.
  Future<PagedResult<AppNotification>> getNotificationsPage(int page);

  /// `POST /api/notifications/{id}/read`: okundu olarak işaretlenmiş bildirim.
  Future<AppNotification> markRead(int id);

  /// `POST /api/notifications/read-all`.
  Future<void> markAllRead();
}
