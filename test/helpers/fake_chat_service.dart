import 'dart:async';

import 'package:kampus_kayip_esya/data/api/app_exception.dart';
import 'package:kampus_kayip_esya/data/chat/chat_service.dart';
import 'package:kampus_kayip_esya/data/models/models.dart';

/// Sunucusuz, elle sürülen sohbet servisi: testler [emit] ile anlık mesaj,
/// [notify] ile bildirim gönderir; gönderilenler [sent] listesinde.
class FakeChatService implements ChatService {
  FakeChatService({this.echoAs});

  /// Verilirse `send` mesajı bu gönderenle [messages] akışına geri yollar
  /// (sunucunun `ReceiveMessage`'ı gibi).
  final ({String id, String name})? echoAs;

  /// Verilirse `send` bu hatayı fırlatır.
  AppException? sendError;

  final sent = <(int, String)>[];
  final joined = <int>[];
  var _nextId = 1000;

  final _messages = StreamController<Message>.broadcast();
  final _notifications = StreamController<AppNotification>.broadcast();
  final _status = StreamController<ChatStatus>.broadcast();
  ChatStatus _current = ChatStatus.connected;
  int? _active;

  void emit(Message m) => _messages.add(m);
  void notify(AppNotification n) => _notifications.add(n);
  void setStatus(ChatStatus s) {
    _current = s;
    _status.add(s);
  }

  @override
  Stream<Message> get messages => _messages.stream;
  @override
  Stream<AppNotification> get notifications => _notifications.stream;
  @override
  Stream<ChatStatus> get statusChanges => _status.stream;
  @override
  ChatStatus get status => _current;
  @override
  int? get activeClaimId => _active;

  @override
  Future<void> connect() async {}
  @override
  Future<void> ensureConnected() async {}
  @override
  Future<void> disconnect() async => _active = null;

  @override
  Future<void> joinClaim(int claimId) async {
    _active = claimId;
    joined.add(claimId);
  }

  @override
  void leaveClaim(int claimId) {
    if (_active == claimId) _active = null;
  }

  @override
  Future<void> send(int claimId, String text) async {
    sent.add((claimId, text));
    final error = sendError;
    if (error != null) throw error;
    final me = echoAs;
    if (me != null) {
      emit(
        Message(
          id: _nextId++,
          claimId: claimId,
          senderId: me.id,
          senderName: me.name,
          text: text,
          sentAt: DateTime.now().toUtc(),
        ),
      );
    }
  }

  @override
  Future<void> dispose() async {}
}
