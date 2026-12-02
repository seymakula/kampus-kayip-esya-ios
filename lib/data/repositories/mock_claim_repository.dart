import '../api/app_exception.dart';
import '../mock/mock_data.dart';
import '../models/models.dart';
import 'claim_repository.dart';

/// Bellekte talepler; kurallar ve hata yanıtları web API ile aynı.
/// Mock kullanıcı id 1 ("Şeyma K.").
class MockClaimRepository implements ClaimRepository {
  MockClaimRepository({
    this.latency = const Duration(milliseconds: 400),
    List<Claim>? claims,
    List<Item>? items,
  }) : _claims = [...(claims ?? mockClaims)],
       _items = items ?? mockItems;

  final Duration latency;
  final List<Claim> _claims;
  final List<Item> _items;

  @override
  Future<Claim> createClaim(
    int itemId, {
    required String answer,
    String? message,
  }) async {
    await Future<void>.delayed(latency);
    final item = _items.where((i) => i.id == itemId).firstOrNull;
    if (item == null ||
        item.type != ItemType.found ||
        item.status != ItemStatus.published) {
      throw const ServerException(
        404,
        'İlan bulunamadı. Talep yalnızca yayındaki "Buldum" ilanlarına açılır.',
      );
    }
    if (item.isOwner) {
      throw const ServerException(
        400,
        'Kendi ilanınız için talep gönderemezsiniz.',
      );
    }
    final errors = {
      'VerificationAnswer': ?ClaimRules.answer(answer),
      'Message': ?ClaimRules.message(message ?? ''),
    };
    if (errors.isNotEmpty) {
      throw ValidationException({
        for (final e in errors.entries) e.key: [e.value],
      });
    }
    if (_claims.any(
      (c) =>
          c.isMine && c.itemId == itemId && c.status != ClaimStatus.cancelled,
    )) {
      throw const ServerException(409, 'Bu ilan için zaten bir talebiniz var.');
    }
    final note = message?.trim();
    final claim = Claim(
      id: _claims.fold(0, (m, c) => c.id > m ? c.id : m) + 1,
      status: ClaimStatus.pending,
      itemId: item.id,
      itemTitle: item.title,
      itemStatus: item.status,
      itemCoverPhotoUrl: item.coverPhoto?.url,
      verificationQuestion: item.verificationQuestion,
      verificationAnswer: answer.trim(),
      message: note == null || note.isEmpty ? null : note,
      claimantName: 'Şeyma K.',
      isMine: true,
      createdAt: DateTime.now().toUtc(),
    );
    _claims.add(claim);
    return claim;
  }

  @override
  Future<List<Claim>> getMyClaims() async {
    await Future<void>.delayed(latency);
    return _claims.where((c) => c.isMine).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }
}
