import '../models/models.dart';

/// Anlık bağlantının durumu (ekrandaki "Bağlanıyor…" şeridi için).
enum ChatStatus { disconnected, connecting, connected, reconnecting }

/// SignalR sohbet bağlantısı (`/hubs/chat`). Uygulamada tek örnek: girişten
/// sonra bağlanır, çıkışta kapanır (`chatServiceProvider`).
///
/// Gelen olaylar akış olarak dağıtılır:
/// - [messages]: hub `ReceiveMessage` (katılınan sohbetlerin mesajları)
/// - [notifications]: hub `Notify` (Barış'ın bildirim rozeti ve yerel
///   bildirimi bu akışı dinler)
abstract class ChatService {
  Stream<Message> get messages;
  Stream<AppNotification> get notifications;

  Stream<ChatStatus> get statusChanges;
  ChatStatus get status;

  /// Açık sohbet; bu sohbetin mesajı için yerel bildirim gösterilmez.
  int? get activeClaimId;

  /// Bağlanır; zaten bağlıysa ya da bağlanıyorsa bekler. Hata fırlatmaz:
  /// bağlanamazsa durum [ChatStatus.disconnected] kalır.
  Future<void> connect();

  /// Kopmuşsa yeniden bağlanır (uygulama ön plana dönünce).
  Future<void> ensureConnected();

  Future<void> disconnect();

  /// Sohbet grubuna katılır (sunucu sohbeti okundu sayar). Yeniden
  /// bağlanınca açık sohbete otomatik tekrar katılır.
  Future<void> joinClaim(int claimId);

  /// Sohbet ekranı kapanınca.
  void leaveClaim(int claimId);

  /// Hub `SendMessage`. Mesajın kendisi [messages] akışından döner.
  /// Hata: `NetworkException` (bağlantı yok) ya da `ServerException`
  /// (sunucu reddetti; ör. "Boş mesaj gönderilemez.").
  Future<void> send(int claimId, String text);

  Future<void> dispose();
}
