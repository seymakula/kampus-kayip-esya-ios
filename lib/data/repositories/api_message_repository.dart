import '../api/api_client.dart';
import '../api/app_exception.dart';
import '../models/models.dart';
import 'message_repository.dart';

/// | İstek                                 | Yanıt |
/// | ------------------------------------- | ----- |
/// | `GET /api/claims/{id}/messages`       | `MessageDto[]` (eskiden yeniye) |
/// | `POST /api/claims/{id}/messages/read` | 204 |
/// | `GET /api/notifications`              | `{ items: NotificationDto[], ... }` |
class ApiMessageRepository implements MessageRepository {
  ApiMessageRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<Message>> getHistory(
    int claimId, {
    DateTime? before,
    int take = MessageRepository.pageSize,
  }) => _client.get(
    '/api/claims/$claimId/messages',
    query: {'before': ?before?.toUtc().toIso8601String(), 'take': take},
    parse: (data) => _parse(
      () => [
        for (final json in data! as List)
          Message.fromJson(json as Map<String, dynamic>),
      ],
    ),
  );

  @override
  Future<void> markRead(int claimId) =>
      _client.post('/api/claims/$claimId/messages/read', parse: (_) {});

  @override
  Future<Set<int>> getUnreadConversationIds() => _client.get(
    '/api/notifications',
    query: {'pageSize': 50},
    parse: (data) => _parse(
      () => {
        for (final json in (data! as Map<String, dynamic>)['items'] as List)
          if (AppNotification.fromJson(json as Map<String, dynamic>)
              case AppNotification(
                isRead: false,
                type: NotificationType.messageReceived,
                :final chatClaimId?,
              ))
            chatClaimId,
      },
    ),
  );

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
