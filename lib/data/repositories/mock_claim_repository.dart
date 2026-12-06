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

  @override
  Future<List<Claim>> getIncomingClaims() async {
    await Future<void>.delayed(latency);
    final ownItems = {for (final i in _items.where((i) => i.isOwner)) i.id};
    return _claims
        .where(
          (c) =>
              !c.isMine &&
              ownItems.contains(c.itemId) &&
              c.status != ClaimStatus.cancelled,
        )
        .toList()
      ..sort((a, b) {
        final byPending = (a.status == ClaimStatus.pending ? 0 : 1)
            .compareTo(b.status == ClaimStatus.pending ? 0 : 1);
        return byPending != 0 ? byPending : b.createdAt.compareTo(a.createdAt);
      });
  }

  @override
  Future<Claim> approveClaim(int claimId) => _decide(claimId, approve: true);

  @override
  Future<Claim> rejectClaim(int claimId) => _decide(claimId, approve: false);

  /// Web `ApproveAsync` / `RejectAsync` ile aynı: yalnızca bekleyen talebe
  /// karar verilir; onaylanınca aynı ilanın diğer bekleyenleri reddedilir.
  Future<Claim> _decide(int claimId, {required bool approve}) async {
    await Future<void>.delayed(latency);
    final index = _claims.indexWhere((c) => c.id == claimId && !c.isMine);
    if (index < 0) throw const ServerException(404, 'Talep bulunamadı.');
    final claim = _claims[index];
    if (claim.status != ClaimStatus.pending) {
      throw const ServerException(409, 'Bu talep artık yanıt beklemiyor.');
    }
    final now = DateTime.now().toUtc();
    final decided = claim.copyWith(
      status: approve ? ClaimStatus.approved : ClaimStatus.rejected,
      canDecide: false,
      decidedAt: now,
    );
    _claims[index] = decided;
    if (approve) {
      for (var i = 0; i < _claims.length; i++) {
        final other = _claims[i];
        if (other.itemId == claim.itemId &&
            other.id != claim.id &&
            other.status == ClaimStatus.pending) {
          _claims[i] = other.copyWith(
            status: ClaimStatus.rejected,
            canDecide: false,
            decidedAt: now,
          );
        }
      }
    }
    return decided;
  }
}
