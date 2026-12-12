import '../models/models.dart';

/// Bildirimler. Ekranlar yalnızca bu arayüzü bilir; mock ve API arasında
/// geçiş `notificationRepositoryProvider` içinde.
abstract class NotificationRepository {
  /// `GET /api/notifications`: en yeni önce.
  Future<List<AppNotification>> getNotifications();

  /// `POST /api/notifications/{id}/read`: okundu olarak işaretlenmiş bildirim.
  Future<AppNotification> markRead(int id);

  /// `POST /api/notifications/read-all`.
  Future<void> markAllRead();
}
