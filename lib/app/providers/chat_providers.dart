import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api/auth_interceptor.dart';
import '../../data/chat/chat_service.dart';
import '../../data/chat/mock_chat_service.dart';
import '../../data/chat/signalr_chat_service.dart';
import '../../data/models/models.dart';
import '../../data/repositories/api_message_repository.dart';
import '../../data/repositories/message_repository.dart';
import '../../data/repositories/mock_message_repository.dart';
import '../../shared/utils/names.dart';
import '../config.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

final messageRepositoryProvider = Provider<MessageRepository>(
  (ref) => useMockData
      ? MockMessageRepository()
      : ApiMessageRepository(ref.watch(apiClientProvider)),
);

/// Uygulamadaki tek SignalR bağlantısı. Giriş yapılınca bağlanır, çıkışta
/// kapanır; API adresi değişirse yeniden kurulur. Uygulama açılışta
/// dinlemeye başlar (`KampusKayipEsyaApp`).
final chatServiceProvider = Provider<ChatService>((ref) {
  final ChatService service;
  if (useMockData) {
    service = MockChatService(
      repository: ref.watch(messageRepositoryProvider) as MockMessageRepository,
      me: () {
        final user = ref.read(authStateProvider).user;
        return (id: user?.id ?? '', name: shortName(user?.fullName ?? ''));
      },
    );
  } else {
    final storage = ref.watch(secureStorageProvider);
    service = SignalRChatService(
      baseUrl: ref.watch(apiBaseUrlProvider),
      readToken: () => storage.read(key: TokenKeys.jwt),
    );
  }

  ref.listen(
    authStateProvider.select((s) => s.isLoggedIn),
    (_, loggedIn) => loggedIn ? service.connect() : service.disconnect(),
    fireImmediately: true,
  );
  ref.onDispose(service.dispose);
  return service;
});

/// Hub `ReceiveMessage`: katılınan sohbetlerin anlık mesajları.
final chatMessagesProvider = StreamProvider<Message>(
  (ref) => ref.watch(chatServiceProvider).messages,
);

/// Hub `Notify`: kullanıcının yeni bildirimleri (bildirim rozeti, yerel
/// bildirim ve sohbet listesi dinler).
final chatNotificationsProvider = StreamProvider<AppNotification>(
  (ref) => ref.watch(chatServiceProvider).notifications,
);

/// Bağlantı durumu; ilk değer bağlantının şu anki durumu.
final chatStatusProvider = StreamProvider<ChatStatus>((ref) async* {
  final service = ref.watch(chatServiceProvider);
  yield service.status;
  yield* service.statusChanges;
});
