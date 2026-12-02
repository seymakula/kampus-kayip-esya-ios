// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'claim.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Claim {

 int get id; ClaimStatus get status; int get itemId; String get itemTitle; ItemStatus get itemStatus; String? get itemCoverPhotoUrl; String? get verificationQuestion;/// Doğrulama sorusunun cevabı: yalnızca talep eden, ilan sahibi ve
/// görevli görür.
 String get verificationAnswer;/// Talep edenin isteğe bağlı notu.
 String? get message;/// "Ad S."
 String get claimantName;/// Talebi bakan kişi mi gönderdi (Taleplerim).
 bool get isMine;/// Bakan kişi bu talebe karar verebilir mi (Gelen talepler).
 bool get canDecide; DateTime get createdAt; DateTime? get decidedAt;
/// Create a copy of Claim
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ClaimCopyWith<Claim> get copyWith => _$ClaimCopyWithImpl<Claim>(this as Claim, _$identity);

  /// Serializes this Claim to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Claim;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Claim&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.itemId, _this.itemId) || other.itemId == _this.itemId)&&(identical(other.itemTitle, _this.itemTitle) || other.itemTitle == _this.itemTitle)&&(identical(other.itemStatus, _this.itemStatus) || other.itemStatus == _this.itemStatus)&&(identical(other.itemCoverPhotoUrl, _this.itemCoverPhotoUrl) || other.itemCoverPhotoUrl == _this.itemCoverPhotoUrl)&&(identical(other.verificationQuestion, _this.verificationQuestion) || other.verificationQuestion == _this.verificationQuestion)&&(identical(other.verificationAnswer, _this.verificationAnswer) || other.verificationAnswer == _this.verificationAnswer)&&(identical(other.message, _this.message) || other.message == _this.message)&&(identical(other.claimantName, _this.claimantName) || other.claimantName == _this.claimantName)&&(identical(other.isMine, _this.isMine) || other.isMine == _this.isMine)&&(identical(other.canDecide, _this.canDecide) || other.canDecide == _this.canDecide)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.decidedAt, _this.decidedAt) || other.decidedAt == _this.decidedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Claim;
  return Object.hash(runtimeType,_this.id,_this.status,_this.itemId,_this.itemTitle,_this.itemStatus,_this.itemCoverPhotoUrl,_this.verificationQuestion,_this.verificationAnswer,_this.message,_this.claimantName,_this.isMine,_this.canDecide,_this.createdAt,_this.decidedAt);
}

@override
String toString() {
  final _this = this as Claim;
  return 'Claim(id: ${_this.id}, status: ${_this.status}, itemId: ${_this.itemId}, itemTitle: ${_this.itemTitle}, itemStatus: ${_this.itemStatus}, itemCoverPhotoUrl: ${_this.itemCoverPhotoUrl}, verificationQuestion: ${_this.verificationQuestion}, verificationAnswer: ${_this.verificationAnswer}, message: ${_this.message}, claimantName: ${_this.claimantName}, isMine: ${_this.isMine}, canDecide: ${_this.canDecide}, createdAt: ${_this.createdAt}, decidedAt: ${_this.decidedAt})';
}


}

/// @nodoc
abstract mixin class $ClaimCopyWith<$Res>  {
  factory $ClaimCopyWith(Claim value, $Res Function(Claim) _then) = _$ClaimCopyWithImpl;
@useResult
$Res call({
 int id, ClaimStatus status, int itemId, String itemTitle, ItemStatus itemStatus, String? itemCoverPhotoUrl, String? verificationQuestion, String verificationAnswer, String? message, String claimantName, bool isMine, bool canDecide, DateTime createdAt, DateTime? decidedAt
});




}
/// @nodoc
class _$ClaimCopyWithImpl<$Res>
    implements $ClaimCopyWith<$Res> {
  _$ClaimCopyWithImpl(this._self, this._then);

  final Claim _self;
  final $Res Function(Claim) _then;

/// Create a copy of Claim
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? status = null,Object? itemId = null,Object? itemTitle = null,Object? itemStatus = null,Object? itemCoverPhotoUrl = freezed,Object? verificationQuestion = freezed,Object? verificationAnswer = null,Object? message = freezed,Object? claimantName = null,Object? isMine = null,Object? canDecide = null,Object? createdAt = null,Object? decidedAt = freezed,}) {
  return _then(Claim(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ClaimStatus,itemId: null == itemId ? _self.itemId : itemId // ignore: cast_nullable_to_non_nullable
as int,itemTitle: null == itemTitle ? _self.itemTitle : itemTitle // ignore: cast_nullable_to_non_nullable
as String,itemStatus: null == itemStatus ? _self.itemStatus : itemStatus // ignore: cast_nullable_to_non_nullable
as ItemStatus,itemCoverPhotoUrl: freezed == itemCoverPhotoUrl ? _self.itemCoverPhotoUrl : itemCoverPhotoUrl // ignore: cast_nullable_to_non_nullable
as String?,verificationQuestion: freezed == verificationQuestion ? _self.verificationQuestion : verificationQuestion // ignore: cast_nullable_to_non_nullable
as String?,verificationAnswer: null == verificationAnswer ? _self.verificationAnswer : verificationAnswer // ignore: cast_nullable_to_non_nullable
as String,message: freezed == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String?,claimantName: null == claimantName ? _self.claimantName : claimantName // ignore: cast_nullable_to_non_nullable
as String,isMine: null == isMine ? _self.isMine : isMine // ignore: cast_nullable_to_non_nullable
as bool,canDecide: null == canDecide ? _self.canDecide : canDecide // ignore: cast_nullable_to_non_nullable
as bool,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,decidedAt: freezed == decidedAt ? _self.decidedAt : decidedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [Claim].
extension ClaimPatterns on Claim {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Claim value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Claim() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Claim value)  $default,){
final _that = this;
switch (_that) {
case _Claim():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Claim value)?  $default,){
final _that = this;
switch (_that) {
case _Claim() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  ClaimStatus status,  int itemId,  String itemTitle,  ItemStatus itemStatus,  String? itemCoverPhotoUrl,  String? verificationQuestion,  String verificationAnswer,  String? message,  String claimantName,  bool isMine,  bool canDecide,  DateTime createdAt,  DateTime? decidedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Claim() when $default != null:
return $default(_that.id,_that.status,_that.itemId,_that.itemTitle,_that.itemStatus,_that.itemCoverPhotoUrl,_that.verificationQuestion,_that.verificationAnswer,_that.message,_that.claimantName,_that.isMine,_that.canDecide,_that.createdAt,_that.decidedAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  ClaimStatus status,  int itemId,  String itemTitle,  ItemStatus itemStatus,  String? itemCoverPhotoUrl,  String? verificationQuestion,  String verificationAnswer,  String? message,  String claimantName,  bool isMine,  bool canDecide,  DateTime createdAt,  DateTime? decidedAt)  $default,) {final _that = this;
switch (_that) {
case _Claim():
return $default(_that.id,_that.status,_that.itemId,_that.itemTitle,_that.itemStatus,_that.itemCoverPhotoUrl,_that.verificationQuestion,_that.verificationAnswer,_that.message,_that.claimantName,_that.isMine,_that.canDecide,_that.createdAt,_that.decidedAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  ClaimStatus status,  int itemId,  String itemTitle,  ItemStatus itemStatus,  String? itemCoverPhotoUrl,  String? verificationQuestion,  String verificationAnswer,  String? message,  String claimantName,  bool isMine,  bool canDecide,  DateTime createdAt,  DateTime? decidedAt)?  $default,) {final _that = this;
switch (_that) {
case _Claim() when $default != null:
return $default(_that.id,_that.status,_that.itemId,_that.itemTitle,_that.itemStatus,_that.itemCoverPhotoUrl,_that.verificationQuestion,_that.verificationAnswer,_that.message,_that.claimantName,_that.isMine,_that.canDecide,_that.createdAt,_that.decidedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Claim implements Claim {
  const _Claim({required this.id, required this.status, required this.itemId, required this.itemTitle, required this.itemStatus, this.itemCoverPhotoUrl, this.verificationQuestion, this.verificationAnswer = '', this.message, required this.claimantName, this.isMine = false, this.canDecide = false, required this.createdAt, this.decidedAt});
  factory _Claim.fromJson(Map<String, dynamic> json) => _$ClaimFromJson(json);

@override final  int id;
@override final  ClaimStatus status;
@override final  int itemId;
@override final  String itemTitle;
@override final  ItemStatus itemStatus;
@override final  String? itemCoverPhotoUrl;
@override final  String? verificationQuestion;
/// Doğrulama sorusunun cevabı: yalnızca talep eden, ilan sahibi ve
/// görevli görür.
@override@JsonKey() final  String verificationAnswer;
/// Talep edenin isteğe bağlı notu.
@override final  String? message;
/// "Ad S."
@override final  String claimantName;
/// Talebi bakan kişi mi gönderdi (Taleplerim).
@override@JsonKey() final  bool isMine;
/// Bakan kişi bu talebe karar verebilir mi (Gelen talepler).
@override@JsonKey() final  bool canDecide;
@override final  DateTime createdAt;
@override final  DateTime? decidedAt;

/// Create a copy of Claim
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ClaimCopyWith<_Claim> get copyWith => __$ClaimCopyWithImpl<_Claim>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ClaimToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Claim&&(identical(other.id, id) || other.id == id)&&(identical(other.status, status) || other.status == status)&&(identical(other.itemId, itemId) || other.itemId == itemId)&&(identical(other.itemTitle, itemTitle) || other.itemTitle == itemTitle)&&(identical(other.itemStatus, itemStatus) || other.itemStatus == itemStatus)&&(identical(other.itemCoverPhotoUrl, itemCoverPhotoUrl) || other.itemCoverPhotoUrl == itemCoverPhotoUrl)&&(identical(other.verificationQuestion, verificationQuestion) || other.verificationQuestion == verificationQuestion)&&(identical(other.verificationAnswer, verificationAnswer) || other.verificationAnswer == verificationAnswer)&&(identical(other.message, message) || other.message == message)&&(identical(other.claimantName, claimantName) || other.claimantName == claimantName)&&(identical(other.isMine, isMine) || other.isMine == isMine)&&(identical(other.canDecide, canDecide) || other.canDecide == canDecide)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.decidedAt, decidedAt) || other.decidedAt == decidedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,status,itemId,itemTitle,itemStatus,itemCoverPhotoUrl,verificationQuestion,verificationAnswer,message,claimantName,isMine,canDecide,createdAt,decidedAt);
}

@override
String toString() {
    return 'Claim(id: $id, status: $status, itemId: $itemId, itemTitle: $itemTitle, itemStatus: $itemStatus, itemCoverPhotoUrl: $itemCoverPhotoUrl, verificationQuestion: $verificationQuestion, verificationAnswer: $verificationAnswer, message: $message, claimantName: $claimantName, isMine: $isMine, canDecide: $canDecide, createdAt: $createdAt, decidedAt: $decidedAt)';
}


}

/// @nodoc
abstract mixin class _$ClaimCopyWith<$Res> implements $ClaimCopyWith<$Res> {
  factory _$ClaimCopyWith(_Claim value, $Res Function(_Claim) _then) = __$ClaimCopyWithImpl;
@override @useResult
$Res call({
 int id, ClaimStatus status, int itemId, String itemTitle, ItemStatus itemStatus, String? itemCoverPhotoUrl, String? verificationQuestion, String verificationAnswer, String? message, String claimantName, bool isMine, bool canDecide, DateTime createdAt, DateTime? decidedAt
});




}
/// @nodoc
class __$ClaimCopyWithImpl<$Res>
    implements _$ClaimCopyWith<$Res> {
  __$ClaimCopyWithImpl(this._self, this._then);

  final _Claim _self;
  final $Res Function(_Claim) _then;

/// Create a copy of Claim
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? status = null,Object? itemId = null,Object? itemTitle = null,Object? itemStatus = null,Object? itemCoverPhotoUrl = freezed,Object? verificationQuestion = freezed,Object? verificationAnswer = null,Object? message = freezed,Object? claimantName = null,Object? isMine = null,Object? canDecide = null,Object? createdAt = null,Object? decidedAt = freezed,}) {
  return _then(_Claim(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ClaimStatus,itemId: null == itemId ? _self.itemId : itemId // ignore: cast_nullable_to_non_nullable
as int,itemTitle: null == itemTitle ? _self.itemTitle : itemTitle // ignore: cast_nullable_to_non_nullable
as String,itemStatus: null == itemStatus ? _self.itemStatus : itemStatus // ignore: cast_nullable_to_non_nullable
as ItemStatus,itemCoverPhotoUrl: freezed == itemCoverPhotoUrl ? _self.itemCoverPhotoUrl : itemCoverPhotoUrl // ignore: cast_nullable_to_non_nullable
as String?,verificationQuestion: freezed == verificationQuestion ? _self.verificationQuestion : verificationQuestion // ignore: cast_nullable_to_non_nullable
as String?,verificationAnswer: null == verificationAnswer ? _self.verificationAnswer : verificationAnswer // ignore: cast_nullable_to_non_nullable
as String,message: freezed == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String?,claimantName: null == claimantName ? _self.claimantName : claimantName // ignore: cast_nullable_to_non_nullable
as String,isMine: null == isMine ? _self.isMine : isMine // ignore: cast_nullable_to_non_nullable
as bool,canDecide: null == canDecide ? _self.canDecide : canDecide // ignore: cast_nullable_to_non_nullable
as bool,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,decidedAt: freezed == decidedAt ? _self.decidedAt : decidedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
