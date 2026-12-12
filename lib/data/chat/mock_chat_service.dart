import 'dart:async';

import '../models/models.dart';
import '../repositories/mock_message_repository.dart';
import 'chat_service.dart';

/// Sunucusuz sohbet: gönderilen mesaj kısa bir gecikmeyle [messages]
/// akışından geri gelir ve bellekteki geçmişe eklenir.
class MockChatService implements ChatService {
  MockChatService({
    required this.repository,
    required this.me,
    this.latency = const Duration(milliseconds: 300),
  });

  final MockMessageRepository repository;

  /// Giriş yapan kullanıcı (kimlik ve kısaltılmış ad).
  final ({String id, String name}) Function() me;
  final Duration latency;

  final _messages = StreamController<Message>.broadcast();
  final _notifications = StreamController<AppNotification>.broadcast();
  final _status = StreamController<ChatStatus>.broadcast();
  ChatStatus _current = ChatStatus.disconnected;
  int? _activeClaimId;

  @override
  Stream<Message> get messages => _messages.stream;

  @override
  Stream<AppNotification> get notifications => _notifications.stream;

  @override
  Stream<ChatStatus> get statusChanges => _status.stream;

  @override
  ChatStatus get status => _current;

  @override
  int? get activeClaimId => _activeClaimId;

  void _set(ChatStatus s) {
    if (_current == s) return;
    _current = s;
    _status.add(s);
  }

  @override
  Future<void> connect() async => _set(ChatStatus.connected);

  @override
  Future<void> ensureConnected() => connect();

  @override
  Future<void> disconnect() async {
    _activeClaimId = null;
    _set(ChatStatus.disconnected);
  }

  @override
  Future<void> joinClaim(int claimId) async => _activeClaimId = claimId;

  @override
  void leaveClaim(int claimId) {
    if (_activeClaimId == claimId) _activeClaimId = null;
  }

  @override
  Future<void> send(int claimId, String text) async {
    await Future<void>.delayed(latency);
    final user = me();
    final message = Message(
      id: repository.nextId,
      claimId: claimId,
      senderId: user.id,
      senderName: user.name,
      text: text.trim(),
      sentAt: DateTime.now().toUtc(),
    );
    repository.add(message);
    _messages.add(message);
  }

  @override
  Future<void> dispose() async {
    await _messages.close();
    await _notifications.close();
    await _status.close();
  }
}
