import '../api/api_client.dart';
import '../api/app_exception.dart';
import '../models/models.dart';
import 'claim_repository.dart';

/// Ortak Web API üzerinden talepler.
///
/// | İstek                          | Yanıt |
/// | ------------------------------ | ----- |
/// | `POST /api/items/{id}/claims`  | `ClaimDto` (201) |
/// | `GET /api/claims/mine`         | `{ items: ClaimDto[], page, pageSize, totalCount }` |
/// | `GET /api/claims/incoming`     | `{ items: ClaimDto[], page, pageSize, totalCount }` |
/// | `POST /api/claims/{id}/approve`| `ClaimDto` |
/// | `POST /api/claims/{id}/reject` | `ClaimDto` |
class ApiClaimRepository implements ClaimRepository {
  ApiClaimRepository(this._client);

  final ApiClient _client;

  @override
  Future<Claim> createClaim(
    int itemId, {
    required String answer,
    String? message,
  }) {
    final note = message?.trim();
    return _client.post(
      '/api/items/$itemId/claims',
      body: {
        'verificationAnswer': answer.trim(),
        if (note != null && note.isNotEmpty) 'message': note,
      },
      parse: (data) => _parse(() => _claim(data! as Map<String, dynamic>)),
    );
  }

  @override
  Future<List<Claim>> getMyClaims() => _list('/api/claims/mine');

  @override
  Future<List<Claim>> getIncomingClaims() => _list('/api/claims/incoming');

  @override
  Future<Claim> approveClaim(int claimId) => _decide(claimId, 'approve');

  @override
  Future<Claim> rejectClaim(int claimId) => _decide(claimId, 'reject');

  Future<List<Claim>> _list(String path) => _client.get(
    path,
    query: {'pageSize': 50},
    parse: (data) => _parse(
      () => [
        for (final json in (data! as Map<String, dynamic>)['items'] as List)
          _claim(json as Map<String, dynamic>),
      ],
    ),
  );

  Future<Claim> _decide(int claimId, String action) => _client.post(
    '/api/claims/$claimId/$action',
    parse: (data) => _parse(() => _claim(data! as Map<String, dynamic>)),
  );

  Claim _claim(Map<String, dynamic> json) {
    final claim = Claim.fromJson(json);
    final cover = claim.itemCoverPhotoUrl;
    return cover == null
        ? claim
        : claim.copyWith(
            itemCoverPhotoUrl: Uri.parse(_client.dio.options.baseUrl)
                .resolve(cover)
                .toString(),
          );
  }

  T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException {
      throw _unexpected;
    } on TypeError {
      throw _unexpected;
    } on ArgumentError {
      // Bilinmeyen enum değeri (json_serializable).
      throw _unexpected;
    }
  }

  static const _unexpected = ServerException(
    200,
    'Sunucudan beklenmeyen bir yanıt alındı.',
  );
}
