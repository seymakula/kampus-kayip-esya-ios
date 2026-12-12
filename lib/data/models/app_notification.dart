import 'package:freezed_annotation/freezed_annotation.dart';

import 'enums.dart';

part 'app_notification.freezed.dart';
part 'app_notification.g.dart';

@freezed
abstract class AppNotification with _$AppNotification {
  const factory AppNotification({
    required int id,
    @JsonKey(unknownEnumValue: NotificationType.other)
    @Default(NotificationType.other)
    NotificationType type,
    required String content,

    /// Web adresi: `/items/{id}`, `/gelen-talepler`, `/taleplerim`,
    /// `/claims/{id}/chat`. Uygulamadaki karşılığı [notificationRoute].
    String? linkUrl,
    @Default(false) bool isRead,
    required DateTime createdAt,
  }) = _AppNotification;

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      _$AppNotificationFromJson(json);
}
