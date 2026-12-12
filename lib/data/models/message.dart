import 'package:freezed_annotation/freezed_annotation.dart';

part 'message.freezed.dart';
part 'message.g.dart';

/// Sohbet mesajı (web `MessageDto`). Geçmiş (`GET /api/claims/{id}/messages`)
/// ve anlık mesaj (hub `ReceiveMessage`) aynı biçimde gelir.
@freezed
abstract class Message with _$Message {
  const factory Message({
    required int id,
    required int claimId,

    /// Gönderenin kimliği (Identity GUID); kendi mesajını ayırmak için
    /// `User.id` ile karşılaştırılır.
    required String senderId,

    /// Kısaltılmış ad ("Ayşe Y."); büro ilanında "Kayıp Eşya Bürosu".
    required String senderName,
    required String text,
    required DateTime sentAt,
  }) = _Message;

  factory Message.fromJson(Map<String, dynamic> json) =>
      _$MessageFromJson(json);
}
