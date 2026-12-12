import '../mock/mock_data.dart';
import '../models/models.dart';
import 'message_repository.dart';

/// Bellekte sohbetler. Gönderilen mesajlar `MockChatService` ile buraya
/// eklenir, böylece sohbet yeniden açılınca görünür.
class MockMessageRepository implements MessageRepository {
  MockMessageRepository({
    this.latency = const Duration(milliseconds: 300),
    List<Message>? messages,
    Set<int>? unread,
  }) : _messages = [...(messages ?? mockMessages)],
       _unread =
           unread ??
           {
             for (final n in mockNotifications)
               if (!n.isRead && n.type == NotificationType.messageReceived)
                 ?n.chatClaimId,
           };

  final Duration latency;
  final List<Message> _messages;
  final Set<int> _unread;

  void add(Message message) => _messages.add(message);

  int get nextId => _messages.fold(0, (m, e) => e.id > m ? e.id : m) + 1;

  @override
  Future<List<Message>> getHistory(
    int claimId, {
    DateTime? before,
    int take = MessageRepository.pageSize,
  }) async {
    await Future<void>.delayed(latency);
    final list =
        _messages
            .where((m) => m.claimId == claimId)
            .where((m) => before == null || m.sentAt.isBefore(before))
            .toList()
          ..sort((a, b) => a.sentAt.compareTo(b.sentAt));
    return list.length <= take ? list : list.sublist(list.length - take);
  }

  @override
  Future<void> markRead(int claimId) async {
    await Future<void>.delayed(latency);
    _unread.remove(claimId);
  }

  @override
  Future<Set<int>> getUnreadConversationIds() async {
    await Future<void>.delayed(latency);
    return {..._unread};
  }
}
