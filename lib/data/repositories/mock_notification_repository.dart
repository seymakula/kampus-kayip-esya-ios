import '../api/app_exception.dart';
import '../mock/mock_data.dart';
import '../models/models.dart';
import 'notification_repository.dart';

/// Bellekte bildirimler; davranış web API ile aynı.
class MockNotificationRepository implements NotificationRepository {
  MockNotificationRepository({
    this.latency = const Duration(milliseconds: 300),
    this.pageSize = NotificationRepository.pageSize,
    List<AppNotification>? notifications,
  }) : _items = [...(notifications ?? mockNotifications)];

  final Duration latency;

  /// Testlerde sayfalamayı az bildirimle denemek için küçültülür.
  final int pageSize;
  final List<AppNotification> _items;

  /// Testler ve demo için: sunucuda yeni bildirim oluşmuş gibi.
  void add(AppNotification notification) => _items.add(notification);

  /// Sunucu var olan bildirimi aynı numarayla güncellemiş gibi.
  void replace(AppNotification notification) => _items
    ..removeWhere((n) => n.id == notification.id)
    ..add(notification);

  @override
  Future<List<AppNotification>> getNotifications() async =>
      (await getNotificationsPage(1)).items;

  @override
  Future<PagedResult<AppNotification>> getNotificationsPage(int page) async {
    await Future<void>.delayed(latency);
    final sorted = [..._items]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return PagedResult(
      items: sorted.skip((page - 1) * pageSize).take(pageSize).toList(),
      page: page,
      pageSize: pageSize,
      totalCount: sorted.length,
    );
  }

  @override
  Future<AppNotification> markRead(int id) async {
    await Future<void>.delayed(latency);
    final i = _items.indexWhere((n) => n.id == id);
    if (i < 0) throw const ServerException(404, 'Bildirim bulunamadı.');
    return _items[i] = _items[i].copyWith(isRead: true);
  }

  @override
  Future<void> markAllRead() async {
    await Future<void>.delayed(latency);
    for (var i = 0; i < _items.length; i++) {
      _items[i] = _items[i].copyWith(isRead: true);
    }
  }
}
