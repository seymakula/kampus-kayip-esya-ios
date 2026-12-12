// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'message.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Message _$MessageFromJson(Map<String, dynamic> json) => _Message(
  id: (json['id'] as num).toInt(),
  claimId: (json['claimId'] as num).toInt(),
  senderId: json['senderId'] as String,
  senderName: json['senderName'] as String,
  text: json['text'] as String,
  sentAt: DateTime.parse(json['sentAt'] as String),
);

Map<String, dynamic> _$MessageToJson(_Message instance) => <String, dynamic>{
  'id': instance.id,
  'claimId': instance.claimId,
  'senderId': instance.senderId,
  'senderName': instance.senderName,
  'text': instance.text,
  'sentAt': instance.sentAt.toIso8601String(),
};
