import 'package:freezed_annotation/freezed_annotation.dart';

import 'enums.dart';

part 'claim.freezed.dart';
part 'claim.g.dart';

/// Sahiplenme talebi (web `ClaimDto`). Talep eden yalnızca kısaltılmış
/// adıyla görünür; e-posta ve kullanıcı Id'si gelmez.
@freezed
abstract class Claim with _$Claim {
  const factory Claim({
    required int id,
    required ClaimStatus status,
    required int itemId,
    required String itemTitle,
    required ItemStatus itemStatus,
    String? itemCoverPhotoUrl,
    String? verificationQuestion,

    /// Doğrulama sorusunun cevabı: yalnızca talep eden, ilan sahibi ve
    /// görevli görür.
    @Default('') String verificationAnswer,

    /// Talep edenin isteğe bağlı notu.
    String? message,

    /// "Ad S."
    required String claimantName,

    /// Talebi bakan kişi mi gönderdi (Taleplerim).
    @Default(false) bool isMine,

    /// Bakan kişi bu talebe karar verebilir mi (Gelen talepler).
    @Default(false) bool canDecide,
    required DateTime createdAt,
    DateTime? decidedAt,
  }) = _Claim;

  factory Claim.fromJson(Map<String, dynamic> json) => _$ClaimFromJson(json);
}
