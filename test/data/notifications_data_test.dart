import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/app/router/app_routes.dart';
import 'package:kampus_kayip_esya/data/api/api_client.dart';
import 'package:kampus_kayip_esya/data/api/app_exception.dart';
import 'package:kampus_kayip_esya/data/models/models.dart';
import 'package:kampus_kayip_esya/data/repositories/api_notification_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_notification_repository.dart';
import 'package:kampus_kayip_esya/features/notifications/notification_links.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.routes);

  final Map<String, (int, Object?)> routes;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, body) = routes[options.path] ?? (404, {'title': 'Yok'});
    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiNotificationRepository _repo(_Adapter adapter) => ApiNotificationRepository(
  ApiClient(baseUrl: 'http://api.test:5080')..dio.httpClientAdapter = adapter,
);

/// Web `NotificationDto`.
Map<String, Object?> _dto(int id, String type, {bool read = false}) => {
  'id': id,
  'type': type,
  'content': 'Bildirim $id',
  'linkUrl': '/gelen-talepler',
  'createdAt': '2026-12-10T09:00:00Z',
  'isRead': read,
};

void main() {
  group('API', () {
    test('liste: GET /api/notifications, türler okunur', () async {
      final adapter = _Adapter({
        '/api/notifications': (
          200,
          {
            'items': [
              _dto(3, 'ClaimReceived'),
              _dto(2, 'MessageReceived', read: true),
              _dto(1, 'BilinmeyenYeniTur'),
            ],
            'page': 1,
            'pageSize': 50,
            'totalCount': 3,
          },
        ),
      });

      final list = await _repo(adapter).getNotifications();

      expect(adapter.requests.single.queryParameters, {
        'page': 1,
        'pageSize': 50,
      });
      expect(list.map((n) => n.type), [
        NotificationType.claimReceived,
        NotificationType.messageReceived,
        // Web'e yeni tür eklenirse uygulama çökmez.
        NotificationType.unknown,
      ]);
      expect(list[1].isRead, isTrue);
      expect(list.first.createdAt, DateTime.utc(2026, 12, 10, 9));
    });

    test('okundu: POST /{id}/read; hepsi: POST /read-all (204)', () async {
      final adapter = _Adapter({
        '/api/notifications/3/read': (
          200,
          _dto(3, 'ClaimReceived', read: true),
        ),
        '/api/notifications/read-all': (204, null),
      });
      final repo = _repo(adapter);

      final read = await repo.markRead(3);
      await repo.markAllRead();

      expect(read.isRead, isTrue);
      expect(adapter.requests.map((r) => '${r.method} ${r.path}'), [
        'POST /api/notifications/3/read',
        'POST /api/notifications/read-all',
      ]);
    });

    test('başkasının bildirimi: 404', () async {
      final adapter = _Adapter({
        '/api/notifications/9/read': (404, {'title': 'Bildirim bulunamadı.'}),
      });

      await expectLater(
        _repo(adapter).markRead(9),
        throwsA(isA<ServerException>().having((e) => e.statusCode, 's', 404)),
      );
    });
  });

  test('mock: en yeni önce, okundu işaretleri', () async {
    final repo = MockNotificationRepository(latency: Duration.zero);

    final list = await repo.getNotifications();
    for (var i = 1; i < list.length; i++) {
      expect(list[i - 1].createdAt.isAfter(list[i].createdAt), isTrue);
    }
    await repo.markRead(list.first.id);
    expect((await repo.getNotifications()).first.isRead, isTrue);
    await repo.markAllRead();
    expect((await repo.getNotifications()).every((n) => n.isRead), isTrue);
  });

  group('bildirim bağlantısı → ekran', () {
    test('web adresleri uygulama rotalarına', () {
      expect(notificationRoute('/items/42'), AppRoutes.itemDetail(42));
      expect(notificationRoute('/gelen-talepler'), AppRoutes.incomingClaims);
      expect(notificationRoute('/taleplerim'), AppRoutes.myClaims);
      expect(notificationRoute('/claims/7/chat'), AppRoutes.chat(7));
    });

    test('bilinmeyen ya da boş bağlantı: ekran açılmaz', () {
      expect(notificationRoute(null), isNull);
      expect(notificationRoute(''), isNull);
      expect(notificationRoute('/bilinmeyen'), isNull);
      expect(notificationRoute('/items/abc'), isNull);
    });
  });
}
