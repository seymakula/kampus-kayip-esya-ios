import '../api/api_client.dart';
import '../api/app_exception.dart';
import '../models/models.dart';
import 'notification_repository.dart';

/// Ortak Web API üzerinden bildirimler.
///
/// | İstek                                 | Yanıt |
/// | ------------------------------------- | ----- |
/// | `GET /api/notifications`              | `{ items: NotificationDto[], page, pageSize, totalCount }` |
/// | `POST /api/notifications/{id}/read`   | `NotificationDto` (başkasının bildirimi 404) |
/// | `POST /api/notifications/read-all`    | 204 |
class ApiNotificationRepository implements NotificationRepository {
  ApiNotificationRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<AppNotification>> getNotifications() async =>
      (await getNotificationsPage(1)).items;

  @override
  Future<PagedResult<AppNotification>> getNotificationsPage(int page) =>
      _client.get(
        '/api/notifications',
        query: {'page': page, 'pageSize': NotificationRepository.pageSize},
        parse: (data) => _parse(
          () => PagedResult.fromJson(
            data! as Map<String, dynamic>,
            (json) => AppNotification.fromJson(json! as Map<String, dynamic>),
          ),
        ),
      );

  @override
  Future<AppNotification> markRead(int id) => _client.post(
    '/api/notifications/$id/read',
    parse: (data) =>
        _parse(() => AppNotification.fromJson(data! as Map<String, dynamic>)),
  );

  @override
  Future<void> markAllRead() =>
      _client.post('/api/notifications/read-all', parse: (_) {});

  T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException {
      throw _unexpected;
    } on TypeError {
      throw _unexpected;
    }
  }

  static const _unexpected = ServerException(
    200,
    'Sunucudan beklenmeyen bir yanıt alındı.',
  );
}
