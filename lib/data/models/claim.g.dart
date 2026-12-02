// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'claim.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Claim _$ClaimFromJson(Map<String, dynamic> json) => _Claim(
  id: (json['id'] as num).toInt(),
  status: $enumDecode(_$ClaimStatusEnumMap, json['status']),
  itemId: (json['itemId'] as num).toInt(),
  itemTitle: json['itemTitle'] as String,
  itemStatus: $enumDecode(_$ItemStatusEnumMap, json['itemStatus']),
  itemCoverPhotoUrl: json['itemCoverPhotoUrl'] as String?,
  verificationQuestion: json['verificationQuestion'] as String?,
  verificationAnswer: json['verificationAnswer'] as String? ?? '',
  message: json['message'] as String?,
  claimantName: json['claimantName'] as String,
  isMine: json['isMine'] as bool? ?? false,
  canDecide: json['canDecide'] as bool? ?? false,
  createdAt: DateTime.parse(json['createdAt'] as String),
  decidedAt: json['decidedAt'] == null
      ? null
      : DateTime.parse(json['decidedAt'] as String),
);

Map<String, dynamic> _$ClaimToJson(_Claim instance) => <String, dynamic>{
  'id': instance.id,
  'status': _$ClaimStatusEnumMap[instance.status]!,
  'itemId': instance.itemId,
  'itemTitle': instance.itemTitle,
  'itemStatus': _$ItemStatusEnumMap[instance.itemStatus]!,
  'itemCoverPhotoUrl': instance.itemCoverPhotoUrl,
  'verificationQuestion': instance.verificationQuestion,
  'verificationAnswer': instance.verificationAnswer,
  'message': instance.message,
  'claimantName': instance.claimantName,
  'isMine': instance.isMine,
  'canDecide': instance.canDecide,
  'createdAt': instance.createdAt.toIso8601String(),
  'decidedAt': instance.decidedAt?.toIso8601String(),
};

const _$ClaimStatusEnumMap = {
  ClaimStatus.pending: 'Pending',
  ClaimStatus.approved: 'Approved',
  ClaimStatus.rejected: 'Rejected',
  ClaimStatus.cancelled: 'Cancelled',
};

const _$ItemStatusEnumMap = {
  ItemStatus.pending: 'Pending',
  ItemStatus.published: 'Published',
  ItemStatus.rejected: 'Rejected',
  ItemStatus.resolved: 'Resolved',
  ItemStatus.archived: 'Archived',
};
