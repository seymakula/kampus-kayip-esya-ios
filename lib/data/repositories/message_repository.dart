import '../models/models.dart';

/// Sohbet geçmişi ve okundu bilgisi (REST). Mesaj gönderme REST ile değil,
/// SignalR hub'ı ile yapılır (`ChatService.send`).
abstract class MessageRepository {
  /// Mesaj sayfası boyutu: sohbet açılınca son 30, yukarı kaydırınca 30 daha.
  static const pageSize = 30;

  /// `GET /api/claims/{id}/messages?before=&take=`: eskiden yeniye.
  /// [before] verilirse o andan önceki en fazla [take] mesaj.
  Future<List<Message>> getHistory(
    int claimId, {
    DateTime? before,
    int take = pageSize,
  });

  /// `POST /api/claims/{id}/messages/read`: karşı tarafın mesajları okundu.
  Future<void> markRead(int claimId);

  /// Okunmamış mesaj bildirimi olan sohbetler (`GET /api/notifications`,
  /// `MessageReceived` ve `/claims/{id}/chat`). Sunucu aynı sohbetin art
  /// arda mesajlarını tek bildirimde topladığı için sayı değil, var/yok.
  Future<Set<int>> getUnreadConversationIds();
}
