import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/claims/claim_providers.dart';
import '../features/home/item_list_provider.dart';
import '../features/item_detail/item_detail_provider.dart';
import '../features/map/map_providers.dart';
import '../features/messages/conversations_provider.dart';
import '../features/my_items/my_items_screen.dart';
import '../features/notifications/notifications_provider.dart';
import '../features/search/search_providers.dart';
import 'providers/auth_provider.dart';
import 'providers/chat_providers.dart';

/// Bağlantı geri gelince açık ekranlar tazelenir. `invalidate` yalnızca
/// kullanılan listeleri yeniden ister; eski veri yenisi gelene kadar
/// ekranda kalır. Açık sohbet eksik mesajlarını kendisi tamamlar
/// (`ChatController`).
void refreshOnReconnect(WidgetRef ref) {
  if (!ref.read(authStateProvider).isLoggedIn) {
    // Uygulama internetsiz açıldıysa kayıtlı oturum şimdi geri yüklenir.
    ref.read(authStateProvider.notifier).retryRestore();
    return;
  }
  ref.read(chatServiceProvider).ensureConnected();
  ref.read(notificationsProvider.notifier).poll();

  ref.invalidate(itemListProvider);
  ref.invalidate(searchResultsProvider);
  ref.invalidate(itemDetailProvider);
  ref.invalidate(categoriesProvider);
  ref.invalidate(locationsProvider);
  ref.invalidate(mapItemsProvider);
  ref.invalidate(myItemsProvider);
  ref.invalidate(myClaimsProvider);
  ref.invalidate(incomingClaimsProvider);
  ref.invalidate(conversationsProvider);
}
