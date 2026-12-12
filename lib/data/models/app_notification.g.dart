// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_notification.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_AppNotification _$AppNotificationFromJson(Map<String, dynamic> json) =>
    _AppNotification(
      id: (json['id'] as num).toInt(),
      type:
          $enumDecodeNullable(
            _$NotificationTypeEnumMap,
            json['type'],
            unknownValue: NotificationType.unknown,
          ) ??
          NotificationType.unknown,
      content: json['content'] as String,
      linkUrl: json['linkUrl'] as String?,
      isRead: json['isRead'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );

Map<String, dynamic> _$AppNotificationToJson(_AppNotification instance) =>
    <String, dynamic>{
      'id': instance.id,
      'type': _$NotificationTypeEnumMap[instance.type]!,
      'content': instance.content,
      'linkUrl': instance.linkUrl,
      'isRead': instance.isRead,
      'createdAt': instance.createdAt.toIso8601String(),
    };

const _$NotificationTypeEnumMap = {
  NotificationType.itemApproved: 'ItemApproved',
  NotificationType.itemRejected: 'ItemRejected',
  NotificationType.claimReceived: 'ClaimReceived',
  NotificationType.claimApproved: 'ClaimApproved',
  NotificationType.claimRejected: 'ClaimRejected',
  NotificationType.messageReceived: 'MessageReceived',
  NotificationType.itemDelivered: 'ItemDelivered',
  NotificationType.itemAtOffice: 'ItemAtOffice',
  NotificationType.unknown: 'unknown',
};
