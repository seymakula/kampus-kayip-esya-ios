import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/data/api/api_client.dart';
import 'package:kampus_kayip_esya/data/api/app_exception.dart';
import 'package:kampus_kayip_esya/data/mock/mock_data.dart';
import 'package:kampus_kayip_esya/data/models/models.dart';
import 'package:kampus_kayip_esya/data/repositories/api_claim_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/api_item_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/item_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_claim_repository.dart';

/// Yola göre (durum kodu, gövde) döndüren, istekleri kaydeden adaptör.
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
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _client(_Adapter adapter) =>
    ApiClient(baseUrl: 'http://api.test:5080')..dio.httpClientAdapter = adapter;

/// Web `ClaimDto` (Dtos/ClaimDtos.cs).
const _claimJson = {
  'id': 41,
  'status': 'Pending',
  'itemId': 2002,
  'itemTitle': 'Siyah deri cüzdan',
  'itemStatus': 'Published',
  'itemCoverPhotoUrl': '/uploads/items/2002/a.jpg',
  'verificationQuestion': 'Cüzdandaki banka kartı hangi bankaya ait?',
  'verificationAnswer': 'Ziraat',
  'message': null,
  'claimantName': 'Şeyma K.',
  'isMine': true,
  'canDecide': false,
  'createdAt': '2026-12-02T09:30:00Z',
  'decidedAt': null,
};

Map<String, Object?> _listItem(int id, String type) => {
  'id': id,
  'type': type,
  'status': 'Published',
  'title': 'İlan $id',
  'categoryId': 3,
  'categoryName': 'Cüzdan',
  'categoryIcon': 'bi-wallet2',
  'locationId': 3,
  'locationName': 'Kütüphane',
  'eventDate': '2026-11-28T00:00:00Z',
  'createdAt': '2026-11-28T10:00:00Z',
  'coverPhotoUrl': null,
};

Item _item({
  required int id,
  ItemType type = ItemType.found,
  ItemStatus status = ItemStatus.published,
  int categoryId = 2,
  int locationId = 3,
  int daysAgo = 0,
  int createdHoursAgo = 0,
}) {
  final now = DateTime(2026, 12, 2);
  return mockItems.first.copyWith(
    id: id,
    type: type,
    status: status,
    category: mockCategories.firstWhere((c) => c.id == categoryId),
    location: mockLocations.firstWhere((l) => l.id == locationId),
    eventDate: now.subtract(Duration(days: daysAgo)),
    createdAt: now.subtract(Duration(hours: createdHoursAgo)),
  );
}

void main() {
  group('ApiClaimRepository', () {
    test('talep: doğru uca web ClaimCreateRequest gövdesi gider', () async {
      final adapter = _Adapter({'/api/items/2002/claims': (201, _claimJson)});
      final claim = await ApiClaimRepository(_client(adapter))
          .createClaim(2002, answer: '  Ziraat  ', message: '   ');

      final req = adapter.requests.single;
      expect(req.method, 'POST');
      // Boş not gönderilmez; cevap kırpılır.
      expect(req.data, {'verificationAnswer': 'Ziraat'});
      expect(claim.id, 41);
      expect(claim.status, ClaimStatus.pending);
      expect(claim.itemStatus, ItemStatus.published);
      expect(claim.isMine, isTrue);
      // Göreli kapak adresi mutlak olur.
      expect(
        claim.itemCoverPhotoUrl,
        'http://api.test:5080/uploads/items/2002/a.jpg',
      );
    });

    test('409 ve 400 ekrana ServerException olarak çıkar', () async {
      final adapter = _Adapter({
        '/api/items/1/claims': (
          409,
          {'title': 'Bu ilan için zaten bir talebiniz var.'},
        ),
        '/api/items/2/claims': (
          400,
          {'title': 'Kendi ilanınız için talep gönderemezsiniz.'},
        ),
      });
      final repo = ApiClaimRepository(_client(adapter));

      await expectLater(
        repo.createClaim(1, answer: 'abc'),
        throwsA(isA<ServerException>().having((e) => e.statusCode, 'kod', 409)),
      );
      await expectLater(
        repo.createClaim(2, answer: 'abc'),
        throwsA(
          isA<ServerException>().having(
            (e) => e.message,
            'mesaj',
            'Kendi ilanınız için talep gönderemezsiniz.',
          ),
        ),
      );
    });

    test('taleplerim: liste yanıtı, bilinmeyen durum çökertmez', () async {
      final adapter = _Adapter({
        '/api/claims/mine': (
          200,
          {
            'items': [
              _claimJson,
              {..._claimJson, 'id': 42, 'status': 'Cancelled'},
            ],
            'page': 1,
            'pageSize': 50,
            'totalCount': 2,
          },
        ),
      });
      final repo = ApiClaimRepository(_client(adapter));
      final claims = await repo.getMyClaims();
      expect(claims.map((c) => c.status), [
        ClaimStatus.pending,
        ClaimStatus.cancelled,
      ]);
      expect(adapter.requests.single.queryParameters['pageSize'], 50);

      final bad = _Adapter({
        '/api/claims/mine': (
          200,
          {
            'items': [
              {..._claimJson, 'status': 'Bilinmeyen'},
            ],
          },
        ),
      });
      await expectLater(
        ApiClaimRepository(_client(bad)).getMyClaims(),
        throwsA(isA<ServerException>()),
      );
    });
  });

  group('MockClaimRepository (web kuralları)', () {
    test('başarılı talep taleplerimde görünür; ikincisi 409', () async {
      final repo = MockClaimRepository(latency: Duration.zero, claims: []);
      final found = mockItems.firstWhere(
        (i) =>
            i.type == ItemType.found &&
            i.status == ItemStatus.published &&
            !i.isOwner,
      );
      final claim = await repo.createClaim(found.id, answer: 'Mavi kart');
      expect(claim.isMine, isTrue);
      expect(claim.verificationQuestion, found.verificationQuestion);
      expect((await repo.getMyClaims()).single.itemId, found.id);

      await expectLater(
        repo.createClaim(found.id, answer: 'Mavi kart'),
        throwsA(isA<ServerException>().having((e) => e.statusCode, 'kod', 409)),
      );
    });

    test('kendi ilanı 400, kayıp ilan 404, kısa cevap doğrulama', () async {
      final repo = MockClaimRepository(latency: Duration.zero, claims: []);
      final own = mockItems.firstWhere(
        (i) => i.isOwner && i.type == ItemType.found,
      );
      final lost = mockItems.firstWhere((i) => i.type == ItemType.lost);
      final other = mockItems.firstWhere(
        (i) =>
            i.type == ItemType.found &&
            i.status == ItemStatus.published &&
            !i.isOwner,
      );

      await expectLater(
        repo.createClaim(own.id, answer: 'abc'),
        throwsA(isA<ServerException>().having((e) => e.statusCode, 'kod', 400)),
      );
      await expectLater(
        repo.createClaim(lost.id, answer: 'abc'),
        throwsA(isA<ServerException>().having((e) => e.statusCode, 'kod', 404)),
      );
      await expectLater(
        repo.createClaim(other.id, answer: 'x'),
        throwsA(
          isA<ValidationException>().having(
            (e) => e.errorFor('verificationAnswer'),
            'alan',
            'Cevap 2–300 karakter olmalıdır.',
          ),
        ),
      );
    });
  });

  group('eşleşmeler', () {
    test('rankMatches: karşı tür, aynı kategori, yayında, ±30 gün', () {
      final base = _item(id: 1, type: ItemType.lost);
      final result = rankMatches(base, [
        base, // kendisi
        _item(id: 2, daysAgo: 3), // eşleşir, 3 gün
        _item(id: 3, daysAgo: 1, locationId: 1), // 1 gün, başka bina
        _item(id: 4, daysAgo: 1), // 1 gün, aynı bina → önce
        _item(id: 5, type: ItemType.lost), // aynı tür
        _item(id: 6, categoryId: 1), // başka kategori
        _item(id: 7, status: ItemStatus.pending), // yayında değil
        _item(id: 8, daysAgo: 31), // 30 günden eski
      ]);
      expect(result.map((i) => i.id), [4, 3, 2]);
    });

    test('rankMatches en fazla take kadar döndürür', () {
      final base = _item(id: 1, type: ItemType.lost);
      final many = [for (var i = 2; i < 20; i++) _item(id: i)];
      expect(rankMatches(base, many), hasLength(10));
      expect(rankMatches(base, many, take: 3), hasLength(3));
    });

    test('API: /matches dizisi ilan listesine çevrilir', () async {
      final adapter = _Adapter({
        '/api/items/1/matches': (
          200,
          [_listItem(9, 'Found'), _listItem(10, 'Found')],
        ),
      });
      final repo = ApiItemRepository(_client(adapter));
      final matches = await repo.getMatches(_item(id: 1, type: ItemType.lost));
      expect(matches.map((i) => i.id), [9, 10]);
      expect(adapter.requests.single.path, '/api/items/1/matches');
    });

    test('API: uç yoksa (404) liste ucundan aynı kuralla hesaplanır', () async {
      final base = _item(id: 1, type: ItemType.lost, categoryId: 3);
      final near = _listItem(9, 'Found')
        ..['eventDate'] = base.eventDate.toUtc().toIso8601String();
      final adapter = _Adapter({
        '/api/items': (
          200,
          {
            'items': [near],
            'page': 1,
            'pageSize': 50,
            'totalCount': 1,
          },
        ),
      });
      final repo = ApiItemRepository(_client(adapter));
      final matches = await repo.getMatches(base);

      expect(matches.map((i) => i.id), [9]);
      final fallback = adapter.requests.last;
      expect(fallback.path, '/api/items');
      expect(fallback.queryParameters['type'], 'Found');
      expect(fallback.queryParameters['categoryId'], 3);
    });

    test('API: 404 dışındaki hata yukarı iletilir', () async {
      final adapter = _Adapter({
        '/api/items/1/matches': (500, {'title': 'Hata'}),
      });
      await expectLater(
        ApiItemRepository(_client(adapter)).getMatches(_item(id: 1)),
        throwsA(isA<ServerException>()),
      );
    });
  });
}
