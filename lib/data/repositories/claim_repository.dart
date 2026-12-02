import '../models/models.dart';

/// Sahiplenme talepleri. Ekranlar yalnızca bu arayüzü bilir; mock ve API
/// arasında geçiş `claimRepositoryProvider` içinde.
///
/// Gelen talepler ve onay/ret bu hafta Barış'ın ekranlarıyla eklenecek.
abstract class ClaimRepository {
  /// `POST /api/items/{id}/claims`. Talep yalnızca yayındaki "Buldum"
  /// ilanına açılır. Hatalar: 400 kendi ilanı ya da doğrulama
  /// (`ValidationException`), 404 ilan talep kabul etmiyor, 409 zaten talep var.
  Future<Claim> createClaim(
    int itemId, {
    required String answer,
    String? message,
  });

  /// `GET /api/claims/mine`: kullanıcının gönderdiği talepler, yeniden eskiye.
  Future<List<Claim>> getMyClaims();
}

/// Web `ClaimCreateRequest` kuralları.
abstract final class ClaimRules {
  static const answerMin = 2;
  static const answerMax = 300;
  static const messageMax = 500;

  static String? answer(String value) {
    final v = value.trim();
    if (v.isEmpty) return 'Doğrulama sorusunun cevabını yazın.';
    if (v.length < answerMin || v.length > answerMax) {
      return 'Cevap $answerMin–$answerMax karakter olmalıdır.';
    }
    return null;
  }

  static String? message(String value) => value.trim().length > messageMax
      ? 'Not en fazla $messageMax karakter olabilir.'
      : null;
}
