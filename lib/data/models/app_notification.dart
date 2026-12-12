import 'package:freezed_annotation/freezed_annotation.dart';

import 'enums.dart';

part 'app_notification.freezed.dart';
part 'app_notification.g.dart';

/// Bildirim (web `NotificationDto`); liste ucu ve hub `Notify` olayı.
@freezed
abstract class AppNotification with _$AppNotification {
  const factory AppNotification({
    required int id,
    @JsonKey(unknownEnumValue: NotificationType.unknown)
    @Default(NotificationType.unknown)
    NotificationType type,
    required String content,

    /// `/items/{id}` veya `/claims/{id}/chat`.
    String? linkUrl,
    @Default(false) bool isRead,
    required DateTime createdAt,
  }) = _AppNotification;

  const AppNotification._();

  /// `/claims/{id}/chat` bağlantısındaki talep (sohbet) numarası.
  int? get chatClaimId {
    final match = RegExp(r'^/claims/(\d+)/chat$').firstMatch(linkUrl ?? '');
    return match == null ? null : int.parse(match.group(1)!);
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      _$AppNotificationFromJson(json);
}
