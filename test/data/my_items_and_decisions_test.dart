import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kampus_kayip_esya/data/api/api_client.dart';
import 'package:kampus_kayip_esya/data/api/app_exception.dart';
import 'package:kampus_kayip_esya/data/mock/mock_data.dart';
import 'package:kampus_kayip_esya/data/models/models.dart';
import 'package:kampus_kayip_esya/data/repositories/api_claim_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/api_item_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_claim_repository.dart';
import 'package:kampus_kayip_esya/data/repositories/mock_item_repository.dart';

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

/// Web `ClaimDto`: ilan sahibinin gördüğü, karar verilebilir gelen talep.
Map<String, Object?> _incoming(int id, {String status = 'Pending'}) => {
  'id': id,
  'status': status,
  'itemId': 2002,
  'itemTitle': 'Siyah deri cüzdan',
  'itemStatus': 'Published',
  'itemCoverPhotoUrl': '/uploads/items/2002/a.jpg',
  'verificationQuestion': 'Cüzdandaki banka kartı hangi bankaya ait?',
  'verificationAnswer': 'Ziraat',
  'message': 'Dün amfide düşürdüm.',
  'claimantName': 'Mehmet K.',
  'isMine': false,
  'canDecide': status == 'Pending',
  'createdAt': '2026-12-02T09:30:00Z',
  'decidedAt': status == 'Pending' ? null : '2026-12-02T10:00:00Z',
};

/// Web `ItemListDto`: sahibinin kendi ilanı.
Map<String, Object?> _ownItem(int id, String status) => {
  'id': id,
  'type': 'Found',
  'status': status,
  'title': 'İlan $id',
  'categoryId': 3,
  'categoryName': 'Cüzdan',
  'categoryIcon': 'bi-wallet2',
  'locationId': 3,
  'locationName': 'Kütüphane',
  'eventDate': '2026-11-28T00:00:00Z',
  'createdAt': '2026-11-28T10:00:00Z',
  'coverPhotoUrl': '/uploads/items/$id/a.jpg',
};

Map<String, Object?> _page(List<Object?> items) => {
  'items': items,
  'page': 1,
  'pageSize': 50,
  'totalCount': items.length,
};

void main() {
  group('API', () {
    test('İlanlarım: GET /api/items/mine, her durum okunur', () async {
      final adapter = _Adapter({
        '/api/items/mine': (
          200,
          _page([_ownItem(7, 'Pending'), _ownItem(8, 'Rejected')]),
        ),
      });
      final items = await ApiItemRepository(_client(adapter)).getMyItems();

      expect(adapter.requests.single.queryParameters, {'pageSize': 50});
      expect(items.map((i) => i.status), [
        ItemStatus.pending,
        ItemStatus.rejected,
      ]);
      expect(
        items.first.coverPhoto?.url,
        'http://api.test:5080/uploads/items/7/a.jpg',
      );
    });

    test('Gelen talepler: GET /api/claims/incoming', () async {
      final adapter = _Adapter({
        '/api/claims/incoming': (
          200,
          _page([_incoming(51), _incoming(52, status: 'Approved')]),
        ),
      });
      final claims = await ApiClaimRepository(_client(adapter))
          .getIncomingClaims();

      expect(adapter.requests.single.method, 'GET');
      expect(claims.map((c) => c.id), [51, 52]);
      expect(claims.first.canDecide, isTrue);
      expect(claims.first.claimantName, 'Mehmet K.');
      expect(claims.last.status, ClaimStatus.approved);
    });

    test('onay ve ret doğru uca POST eder, güncel talebi döndürür', () async {
      final adapter = _Adapter({
        '/api/claims/51/approve': (200, _incoming(51, status: 'Approved')),
        '/api/claims/52/reject': (200, _incoming(52, status: 'Rejected')),
      });
      final repo = ApiClaimRepository(_client(adapter));

      final approved = await repo.approveClaim(51);
      final rejected = await repo.rejectClaim(52);

      expect(adapter.requests.map((r) => '${r.method} ${r.path}'), [
        'POST /api/claims/51/approve',
        'POST /api/claims/52/reject',
      ]);
      expect(approved.status, ClaimStatus.approved);
      expect(approved.canDecide, isFalse);
      expect(rejected.status, ClaimStatus.rejected);
    });

    test('artık beklemeyen talep: 409 sunucunun mesajıyla gelir', () async {
      final adapter = _Adapter({
        '/api/claims/51/approve': (
          409,
          {'title': 'Bu talep artık yanıt beklemiyor.'},
        ),
      });

      await expectLater(
        ApiClaimRepository(_client(adapter)).approveClaim(51),
        throwsA(
          isA<ServerException>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having(
                (e) => e.message,
                'message',
                'Bu talep artık yanıt beklemiyor.',
              ),
        ),
      );
    });
  });

  group('Mock (web kurallarıyla aynı)', () {
    Claim claim(int id, {int itemId = 4, bool mine = false}) => Claim(
      id: id,
      status: ClaimStatus.pending,
      itemId: itemId,
      itemTitle: 'İlan $itemId',
      itemStatus: ItemStatus.published,
      verificationAnswer: 'cevap $id',
      claimantName: 'Kişi $id',
      isMine: mine,
      canDecide: !mine,
      createdAt: DateTime.utc(2026, 12, id),
    );

    test(
      'İlanlarım yalnızca kullanıcının ilanları, onay bekleyenler dahil',
      () async {
        final items = await MockItemRepository(latency: Duration.zero)
            .getMyItems();

        expect(items, isNotEmpty);
        expect(items.every((i) => i.isOwner), isTrue);
        expect(items.any((i) => i.status == ItemStatus.pending), isTrue);
      },
    );

    test('gelen talepler: kendi talebim yok, bekleyen önce', () async {
      final repo = MockClaimRepository(latency: Duration.zero);
      final incoming = await repo.getIncomingClaims();

      expect(incoming, isNotEmpty);
      expect(incoming.any((c) => c.isMine), isFalse);
      expect(incoming.first.status, ClaimStatus.pending);
      final ownItems = {
        for (final i in mockItems.where((i) => i.isOwner)) i.id,
      };
      expect(incoming.every((c) => ownItems.contains(c.itemId)), isTrue);
    });

    test(
      'onaylanınca aynı ilanın diğer bekleyen talepleri reddedilir',
      () async {
        final repo = MockClaimRepository(
          latency: Duration.zero,
          claims: [claim(1), claim(2), claim(3, itemId: 5)],
        );

        final approved = await repo.approveClaim(1);
        final incoming = await repo.getIncomingClaims();
        ClaimStatus statusOf(int id) =>
            incoming.firstWhere((c) => c.id == id).status;

        expect(approved.status, ClaimStatus.approved);
        expect(statusOf(2), ClaimStatus.rejected);
        // Başka ilanın talebi etkilenmez.
        expect(statusOf(3), ClaimStatus.pending);
        expect(incoming.where((c) => c.canDecide).map((c) => c.id), [3]);
      },
    );

    test('karar verilmiş talebe ikinci karar 409', () async {
      final repo = MockClaimRepository(
        latency: Duration.zero,
        claims: [claim(1)],
      );
      await repo.rejectClaim(1);

      await expectLater(
        repo.approveClaim(1),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'status', 409),
        ),
      );
    });

    test('kendi gönderdiğim talebe karar verilemez (404)', () async {
      final repo = MockClaimRepository(
        latency: Duration.zero,
        claims: [claim(1, mine: true)],
      );

      await expectLater(
        repo.approveClaim(1),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'status', 404),
        ),
      );
    });
  });
}
