import '../../app/router/app_routes.dart';

final _itemLink = RegExp(r'^/items/(\d+)$');
final _chatLink = RegExp(r'^/claims/(\d+)/chat$');

/// Web'in bildirim bağlantısının uygulamadaki karşılığı; bilinmiyorsa `null`
/// (bildirim yine okundu sayılır, yalnızca bir ekran açılmaz).
///
/// | Web                   | Uygulama          |
/// | --------------------- | ----------------- |
/// | `/items/{id}`         | İlan detayı       |
/// | `/gelen-talepler`     | Gelen talepler    |
/// | `/taleplerim`         | Taleplerim        |
/// | `/claims/{id}/chat`   | O sohbet          |
String? notificationRoute(String? link) {
  if (link == null || link.isEmpty) return null;
  final path = Uri.tryParse(link)?.path ?? link;

  final item = _itemLink.firstMatch(path);
  if (item != null) return AppRoutes.itemDetail(int.parse(item.group(1)!));
  final chat = _chatLink.firstMatch(path);
  if (chat != null) return AppRoutes.chat(int.parse(chat.group(1)!));
  return switch (path) {
    '/gelen-talepler' => AppRoutes.incomingClaims,
    '/taleplerim' => AppRoutes.myClaims,
    _ => null,
  };
}
