import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/data/api/api_client.dart';
import 'package:kampus_kayip_esya/data/models/models.dart';
import 'package:kampus_kayip_esya/data/repositories/api_message_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_message_repository.dart';
import 'package:kampus_kayip_esya/shared/utils/names.dart';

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

ApiMessageRepository _repo(_Adapter a) => ApiMessageRepository(
  ApiClient(baseUrl: 'http://api.test:5080')..dio.httpClientAdapter = a,
);

/// Web `MessageDto` / hub `ReceiveMessage`.
Map<String, Object?> _msg(int id, String sender, String text) => {
  'id': id,
  'claimId': 7,
  'senderId': sender,
  'senderName': 'Ayşe Y.',
  'text': text,
  'sentAt': '2026-12-12T09:0$id:00Z',
};

Map<String, Object?> _notif(
  int id,
  String type,
  String? link, {
  bool read = false,
}) => {
  'id': id,
  'type': type,
  'content': 'x',
  'linkUrl': link,
  'createdAt': '2026-12-12T09:00:00Z',
  'isRead': read,
};

void main() {
  test('geçmiş: before ve take sorguda; eskiden yeniye mesajlar', () async {
    final adapter = _Adapter({
      '/api/claims/7/messages': (
        200,
        [_msg(1, 'guid-a', 'Merhaba'), _msg(2, 'guid-b', 'Selam')],
      ),
    });
    final list = await _repo(adapter)
        .getHistory(7, before: DateTime.utc(2026, 12, 12, 10), take: 30);

    expect(list.map((m) => m.text), ['Merhaba', 'Selam']);
    expect(list.first.senderId, 'guid-a');
    final q = adapter.requests.single.queryParameters;
    expect(q['take'], 30);
    expect(q['before'], '2026-12-12T10:00:00.000Z');
  });

  test('okundu: POST .../messages/read (204)', () async {
    final adapter = _Adapter({'/api/claims/7/messages/read': (204, null)});
    await _repo(adapter).markRead(7);
    expect(adapter.requests.single.method, 'POST');
  });

  test('okunmamış sohbetler: yalnızca okunmamış MessageReceived '
      've /claims/{id}/chat bağlantısı', () async {
    final adapter = _Adapter({
      '/api/notifications': (
        200,
        {
          'items': [
            _notif(1, 'MessageReceived', '/claims/7/chat'),
            _notif(2, 'MessageReceived', '/claims/8/chat', read: true),
            _notif(3, 'ClaimApproved', '/claims/9/chat'),
            _notif(4, 'MessageReceived', '/items/4'),
            _notif(5, 'YeniBirTur', '/claims/10/chat'),
          ],
          'page': 1,
          'pageSize': 50,
          'totalCount': 5,
        },
      ),
    });
    expect(await _repo(adapter).getUnreadConversationIds(), {7});
  });

  test('bildirim: bilinmeyen tür çökertmez, sohbet numarası okunur', () {
    final n = AppNotification.fromJson(
      _notif(1, 'YeniBirTur', '/claims/12/chat'),
    );
    expect(n.type, NotificationType.unknown);
    expect(n.chatClaimId, 12);
    expect(
      AppNotification.fromJson(_notif(2, 'ItemApproved', '/items/3'))
          .chatClaimId,
      isNull,
    );
  });

  test('mock geçmiş: before ile sayfalı, son take kadar', () async {
    final repo = MockMessageRepository(
      latency: Duration.zero,
      messages: [
        for (var i = 1; i <= 5; i++)
          Message(
            id: i,
            claimId: 1,
            senderId: 'u1',
            senderName: 'Şeyma K.',
            text: 'm$i',
            sentAt: DateTime.utc(2026, 12, 1, i),
          ),
      ],
      unread: {1},
    );
    expect((await repo.getHistory(1, take: 2)).map((m) => m.text), [
      'm4',
      'm5',
    ]);
    expect(
      (await repo.getHistory(
        1,
        before: DateTime.utc(2026, 12, 1, 4),
        take: 2,
      )).map((m) => m.text),
      ['m2', 'm3'],
    );
    await repo.markRead(1);
    expect(await repo.getUnreadConversationIds(), isEmpty);
  });

  test('kısaltılmış ad ve baş harfler', () {
    expect(shortName('Şeyma Kula'), 'Şeyma K.');
    expect(shortName('  Ali  Veli Can '), 'Ali Veli C.');
    expect(shortName('Barış'), 'Barış');
    expect(initials('Mehmet D.'), 'MD');
    expect(initials('Kayıp Eşya Bürosu'), 'KE');
  });
}
