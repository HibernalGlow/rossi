// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'local_preference_provider.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$LocalBookshelfPreference implements DiagnosticableTreeMixin {

/// 0 表示按屏宽自适应；2-5 为固定列数。
@JsonKey(fromJson: _readGridColumns) int get gridColumns;
/// Create a copy of LocalBookshelfPreference
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalBookshelfPreferenceCopyWith<LocalBookshelfPreference> get copyWith => _$LocalBookshelfPreferenceCopyWithImpl<LocalBookshelfPreference>(this as LocalBookshelfPreference, _$identity);

  /// Serializes this LocalBookshelfPreference to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as LocalBookshelfPreference;
  properties
    ..add(DiagnosticsProperty('type', 'LocalBookshelfPreference'))
    ..add(DiagnosticsProperty('gridColumns', _this.gridColumns));
}

@override
bool operator ==(Object other) {
  final _this = this as LocalBookshelfPreference;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalBookshelfPreference&&(identical(other.gridColumns, _this.gridColumns) || other.gridColumns == _this.gridColumns));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LocalBookshelfPreference;
  return Object.hash(runtimeType,_this.gridColumns);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as LocalBookshelfPreference;
  return 'LocalBookshelfPreference(gridColumns: ${_this.gridColumns})';
}


}

/// @nodoc
abstract mixin class $LocalBookshelfPreferenceCopyWith<$Res>  {
  factory $LocalBookshelfPreferenceCopyWith(LocalBookshelfPreference value, $Res Function(LocalBookshelfPreference) _then) = _$LocalBookshelfPreferenceCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _readGridColumns) int gridColumns
});




}
/// @nodoc
class _$LocalBookshelfPreferenceCopyWithImpl<$Res>
    implements $LocalBookshelfPreferenceCopyWith<$Res> {
  _$LocalBookshelfPreferenceCopyWithImpl(this._self, this._then);

  final LocalBookshelfPreference _self;
  final $Res Function(LocalBookshelfPreference) _then;

/// Create a copy of LocalBookshelfPreference
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? gridColumns = null,}) {
  return _then(LocalBookshelfPreference(
gridColumns: null == gridColumns ? _self.gridColumns : gridColumns // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [LocalBookshelfPreference].
extension LocalBookshelfPreferencePatterns on LocalBookshelfPreference {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalBookshelfPreference value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalBookshelfPreference() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalBookshelfPreference value)  $default,){
final _that = this;
switch (_that) {
case _LocalBookshelfPreference():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalBookshelfPreference value)?  $default,){
final _that = this;
switch (_that) {
case _LocalBookshelfPreference() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _readGridColumns)  int gridColumns)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalBookshelfPreference() when $default != null:
return $default(_that.gridColumns);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _readGridColumns)  int gridColumns)  $default,) {final _that = this;
switch (_that) {
case _LocalBookshelfPreference():
return $default(_that.gridColumns);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _readGridColumns)  int gridColumns)?  $default,) {final _that = this;
switch (_that) {
case _LocalBookshelfPreference() when $default != null:
return $default(_that.gridColumns);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LocalBookshelfPreference extends LocalBookshelfPreference with DiagnosticableTreeMixin {
  const _LocalBookshelfPreference({@JsonKey(fromJson: _readGridColumns) this.gridColumns = 0}): super._();
  factory _LocalBookshelfPreference.fromJson(Map<String, dynamic> json) => _$LocalBookshelfPreferenceFromJson(json);

/// 0 表示按屏宽自适应；2-5 为固定列数。
@override@JsonKey(fromJson: _readGridColumns) final  int gridColumns;

/// Create a copy of LocalBookshelfPreference
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalBookshelfPreferenceCopyWith<_LocalBookshelfPreference> get copyWith => __$LocalBookshelfPreferenceCopyWithImpl<_LocalBookshelfPreference>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LocalBookshelfPreferenceToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'LocalBookshelfPreference'))
    ..add(DiagnosticsProperty('gridColumns', gridColumns));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalBookshelfPreference&&(identical(other.gridColumns, gridColumns) || other.gridColumns == gridColumns));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,gridColumns);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'LocalBookshelfPreference(gridColumns: $gridColumns)';
}


}

/// @nodoc
abstract mixin class _$LocalBookshelfPreferenceCopyWith<$Res> implements $LocalBookshelfPreferenceCopyWith<$Res> {
  factory _$LocalBookshelfPreferenceCopyWith(_LocalBookshelfPreference value, $Res Function(_LocalBookshelfPreference) _then) = __$LocalBookshelfPreferenceCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _readGridColumns) int gridColumns
});




}
/// @nodoc
class __$LocalBookshelfPreferenceCopyWithImpl<$Res>
    implements _$LocalBookshelfPreferenceCopyWith<$Res> {
  __$LocalBookshelfPreferenceCopyWithImpl(this._self, this._then);

  final _LocalBookshelfPreference _self;
  final $Res Function(_LocalBookshelfPreference) _then;

/// Create a copy of LocalBookshelfPreference
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? gridColumns = null,}) {
  return _then(_LocalBookshelfPreference(
gridColumns: null == gridColumns ? _self.gridColumns : gridColumns // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$LocalWebtoonPreference implements DiagnosticableTreeMixin {

 bool get limitEnabled;@JsonKey(fromJson: _readSpeedPercent) int get speedPercent;
/// Create a copy of LocalWebtoonPreference
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalWebtoonPreferenceCopyWith<LocalWebtoonPreference> get copyWith => _$LocalWebtoonPreferenceCopyWithImpl<LocalWebtoonPreference>(this as LocalWebtoonPreference, _$identity);

  /// Serializes this LocalWebtoonPreference to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as LocalWebtoonPreference;
  properties
    ..add(DiagnosticsProperty('type', 'LocalWebtoonPreference'))
    ..add(DiagnosticsProperty('limitEnabled', _this.limitEnabled))..add(DiagnosticsProperty('speedPercent', _this.speedPercent));
}

@override
bool operator ==(Object other) {
  final _this = this as LocalWebtoonPreference;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalWebtoonPreference&&(identical(other.limitEnabled, _this.limitEnabled) || other.limitEnabled == _this.limitEnabled)&&(identical(other.speedPercent, _this.speedPercent) || other.speedPercent == _this.speedPercent));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LocalWebtoonPreference;
  return Object.hash(runtimeType,_this.limitEnabled,_this.speedPercent);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as LocalWebtoonPreference;
  return 'LocalWebtoonPreference(limitEnabled: ${_this.limitEnabled}, speedPercent: ${_this.speedPercent})';
}


}

/// @nodoc
abstract mixin class $LocalWebtoonPreferenceCopyWith<$Res>  {
  factory $LocalWebtoonPreferenceCopyWith(LocalWebtoonPreference value, $Res Function(LocalWebtoonPreference) _then) = _$LocalWebtoonPreferenceCopyWithImpl;
@useResult
$Res call({
 bool limitEnabled,@JsonKey(fromJson: _readSpeedPercent) int speedPercent
});




}
/// @nodoc
class _$LocalWebtoonPreferenceCopyWithImpl<$Res>
    implements $LocalWebtoonPreferenceCopyWith<$Res> {
  _$LocalWebtoonPreferenceCopyWithImpl(this._self, this._then);

  final LocalWebtoonPreference _self;
  final $Res Function(LocalWebtoonPreference) _then;

/// Create a copy of LocalWebtoonPreference
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? limitEnabled = null,Object? speedPercent = null,}) {
  return _then(LocalWebtoonPreference(
limitEnabled: null == limitEnabled ? _self.limitEnabled : limitEnabled // ignore: cast_nullable_to_non_nullable
as bool,speedPercent: null == speedPercent ? _self.speedPercent : speedPercent // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [LocalWebtoonPreference].
extension LocalWebtoonPreferencePatterns on LocalWebtoonPreference {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalWebtoonPreference value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalWebtoonPreference() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalWebtoonPreference value)  $default,){
final _that = this;
switch (_that) {
case _LocalWebtoonPreference():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalWebtoonPreference value)?  $default,){
final _that = this;
switch (_that) {
case _LocalWebtoonPreference() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool limitEnabled, @JsonKey(fromJson: _readSpeedPercent)  int speedPercent)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalWebtoonPreference() when $default != null:
return $default(_that.limitEnabled,_that.speedPercent);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool limitEnabled, @JsonKey(fromJson: _readSpeedPercent)  int speedPercent)  $default,) {final _that = this;
switch (_that) {
case _LocalWebtoonPreference():
return $default(_that.limitEnabled,_that.speedPercent);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool limitEnabled, @JsonKey(fromJson: _readSpeedPercent)  int speedPercent)?  $default,) {final _that = this;
switch (_that) {
case _LocalWebtoonPreference() when $default != null:
return $default(_that.limitEnabled,_that.speedPercent);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LocalWebtoonPreference extends LocalWebtoonPreference with DiagnosticableTreeMixin {
  const _LocalWebtoonPreference({this.limitEnabled = false, @JsonKey(fromJson: _readSpeedPercent) this.speedPercent = defaultWebtoonScrollSpeedPercent}): super._();
  factory _LocalWebtoonPreference.fromJson(Map<String, dynamic> json) => _$LocalWebtoonPreferenceFromJson(json);

@override@JsonKey() final  bool limitEnabled;
@override@JsonKey(fromJson: _readSpeedPercent) final  int speedPercent;

/// Create a copy of LocalWebtoonPreference
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalWebtoonPreferenceCopyWith<_LocalWebtoonPreference> get copyWith => __$LocalWebtoonPreferenceCopyWithImpl<_LocalWebtoonPreference>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LocalWebtoonPreferenceToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'LocalWebtoonPreference'))
    ..add(DiagnosticsProperty('limitEnabled', limitEnabled))..add(DiagnosticsProperty('speedPercent', speedPercent));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalWebtoonPreference&&(identical(other.limitEnabled, limitEnabled) || other.limitEnabled == limitEnabled)&&(identical(other.speedPercent, speedPercent) || other.speedPercent == speedPercent));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,limitEnabled,speedPercent);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'LocalWebtoonPreference(limitEnabled: $limitEnabled, speedPercent: $speedPercent)';
}


}

/// @nodoc
abstract mixin class _$LocalWebtoonPreferenceCopyWith<$Res> implements $LocalWebtoonPreferenceCopyWith<$Res> {
  factory _$LocalWebtoonPreferenceCopyWith(_LocalWebtoonPreference value, $Res Function(_LocalWebtoonPreference) _then) = __$LocalWebtoonPreferenceCopyWithImpl;
@override @useResult
$Res call({
 bool limitEnabled,@JsonKey(fromJson: _readSpeedPercent) int speedPercent
});




}
/// @nodoc
class __$LocalWebtoonPreferenceCopyWithImpl<$Res>
    implements _$LocalWebtoonPreferenceCopyWith<$Res> {
  __$LocalWebtoonPreferenceCopyWithImpl(this._self, this._then);

  final _LocalWebtoonPreference _self;
  final $Res Function(_LocalWebtoonPreference) _then;

/// Create a copy of LocalWebtoonPreference
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? limitEnabled = null,Object? speedPercent = null,}) {
  return _then(_LocalWebtoonPreference(
limitEnabled: null == limitEnabled ? _self.limitEnabled : limitEnabled // ignore: cast_nullable_to_non_nullable
as bool,speedPercent: null == speedPercent ? _self.speedPercent : speedPercent // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$LocalPluginHomePreference implements DiagnosticableTreeMixin {

/// 空串表示没有记忆。
@JsonKey(fromJson: _readText) String get homePluginId;@JsonKey(fromJson: _readText) String get cloudFavoritePluginId;
/// Create a copy of LocalPluginHomePreference
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalPluginHomePreferenceCopyWith<LocalPluginHomePreference> get copyWith => _$LocalPluginHomePreferenceCopyWithImpl<LocalPluginHomePreference>(this as LocalPluginHomePreference, _$identity);

  /// Serializes this LocalPluginHomePreference to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as LocalPluginHomePreference;
  properties
    ..add(DiagnosticsProperty('type', 'LocalPluginHomePreference'))
    ..add(DiagnosticsProperty('homePluginId', _this.homePluginId))..add(DiagnosticsProperty('cloudFavoritePluginId', _this.cloudFavoritePluginId));
}

@override
bool operator ==(Object other) {
  final _this = this as LocalPluginHomePreference;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalPluginHomePreference&&(identical(other.homePluginId, _this.homePluginId) || other.homePluginId == _this.homePluginId)&&(identical(other.cloudFavoritePluginId, _this.cloudFavoritePluginId) || other.cloudFavoritePluginId == _this.cloudFavoritePluginId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LocalPluginHomePreference;
  return Object.hash(runtimeType,_this.homePluginId,_this.cloudFavoritePluginId);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as LocalPluginHomePreference;
  return 'LocalPluginHomePreference(homePluginId: ${_this.homePluginId}, cloudFavoritePluginId: ${_this.cloudFavoritePluginId})';
}


}

/// @nodoc
abstract mixin class $LocalPluginHomePreferenceCopyWith<$Res>  {
  factory $LocalPluginHomePreferenceCopyWith(LocalPluginHomePreference value, $Res Function(LocalPluginHomePreference) _then) = _$LocalPluginHomePreferenceCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _readText) String homePluginId,@JsonKey(fromJson: _readText) String cloudFavoritePluginId
});




}
/// @nodoc
class _$LocalPluginHomePreferenceCopyWithImpl<$Res>
    implements $LocalPluginHomePreferenceCopyWith<$Res> {
  _$LocalPluginHomePreferenceCopyWithImpl(this._self, this._then);

  final LocalPluginHomePreference _self;
  final $Res Function(LocalPluginHomePreference) _then;

/// Create a copy of LocalPluginHomePreference
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? homePluginId = null,Object? cloudFavoritePluginId = null,}) {
  return _then(LocalPluginHomePreference(
homePluginId: null == homePluginId ? _self.homePluginId : homePluginId // ignore: cast_nullable_to_non_nullable
as String,cloudFavoritePluginId: null == cloudFavoritePluginId ? _self.cloudFavoritePluginId : cloudFavoritePluginId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [LocalPluginHomePreference].
extension LocalPluginHomePreferencePatterns on LocalPluginHomePreference {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalPluginHomePreference value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalPluginHomePreference() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalPluginHomePreference value)  $default,){
final _that = this;
switch (_that) {
case _LocalPluginHomePreference():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalPluginHomePreference value)?  $default,){
final _that = this;
switch (_that) {
case _LocalPluginHomePreference() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _readText)  String homePluginId, @JsonKey(fromJson: _readText)  String cloudFavoritePluginId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalPluginHomePreference() when $default != null:
return $default(_that.homePluginId,_that.cloudFavoritePluginId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _readText)  String homePluginId, @JsonKey(fromJson: _readText)  String cloudFavoritePluginId)  $default,) {final _that = this;
switch (_that) {
case _LocalPluginHomePreference():
return $default(_that.homePluginId,_that.cloudFavoritePluginId);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _readText)  String homePluginId, @JsonKey(fromJson: _readText)  String cloudFavoritePluginId)?  $default,) {final _that = this;
switch (_that) {
case _LocalPluginHomePreference() when $default != null:
return $default(_that.homePluginId,_that.cloudFavoritePluginId);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LocalPluginHomePreference extends LocalPluginHomePreference with DiagnosticableTreeMixin {
  const _LocalPluginHomePreference({@JsonKey(fromJson: _readText) this.homePluginId = '', @JsonKey(fromJson: _readText) this.cloudFavoritePluginId = ''}): super._();
  factory _LocalPluginHomePreference.fromJson(Map<String, dynamic> json) => _$LocalPluginHomePreferenceFromJson(json);

/// 空串表示没有记忆。
@override@JsonKey(fromJson: _readText) final  String homePluginId;
@override@JsonKey(fromJson: _readText) final  String cloudFavoritePluginId;

/// Create a copy of LocalPluginHomePreference
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalPluginHomePreferenceCopyWith<_LocalPluginHomePreference> get copyWith => __$LocalPluginHomePreferenceCopyWithImpl<_LocalPluginHomePreference>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LocalPluginHomePreferenceToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'LocalPluginHomePreference'))
    ..add(DiagnosticsProperty('homePluginId', homePluginId))..add(DiagnosticsProperty('cloudFavoritePluginId', cloudFavoritePluginId));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalPluginHomePreference&&(identical(other.homePluginId, homePluginId) || other.homePluginId == homePluginId)&&(identical(other.cloudFavoritePluginId, cloudFavoritePluginId) || other.cloudFavoritePluginId == cloudFavoritePluginId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,homePluginId,cloudFavoritePluginId);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'LocalPluginHomePreference(homePluginId: $homePluginId, cloudFavoritePluginId: $cloudFavoritePluginId)';
}


}

/// @nodoc
abstract mixin class _$LocalPluginHomePreferenceCopyWith<$Res> implements $LocalPluginHomePreferenceCopyWith<$Res> {
  factory _$LocalPluginHomePreferenceCopyWith(_LocalPluginHomePreference value, $Res Function(_LocalPluginHomePreference) _then) = __$LocalPluginHomePreferenceCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _readText) String homePluginId,@JsonKey(fromJson: _readText) String cloudFavoritePluginId
});




}
/// @nodoc
class __$LocalPluginHomePreferenceCopyWithImpl<$Res>
    implements _$LocalPluginHomePreferenceCopyWith<$Res> {
  __$LocalPluginHomePreferenceCopyWithImpl(this._self, this._then);

  final _LocalPluginHomePreference _self;
  final $Res Function(_LocalPluginHomePreference) _then;

/// Create a copy of LocalPluginHomePreference
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? homePluginId = null,Object? cloudFavoritePluginId = null,}) {
  return _then(_LocalPluginHomePreference(
homePluginId: null == homePluginId ? _self.homePluginId : homePluginId // ignore: cast_nullable_to_non_nullable
as String,cloudFavoritePluginId: null == cloudFavoritePluginId ? _self.cloudFavoritePluginId : cloudFavoritePluginId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$LocalRealSrPreference implements DiagnosticableTreeMixin {

 bool get autoUpscale;@JsonKey(fromJson: _readResolutionThreshold) RealSrResolutionThreshold get resolutionThreshold;/// 并发数；0 表示沿用当前平台推荐值。
@JsonKey(fromJson: _readConcurrency) int get concurrency;@JsonKey(fromJson: _readTileSize) int get tileSize;@JsonKey(fromJson: _readNoiseLevel) RealSrNoiseLevel get noiseLevel;/// CoreML 模型族 id；空串表示默认族。
@JsonKey(fromJson: _readText) String get coreMlFamilyId;/// CoreML 模型变体文件名；空串表示该族第一个变体。
@JsonKey(fromJson: _readText) String get coreMlVariantFileName;@JsonKey(fromJson: _readAndroidNcnnMode) AndroidNcnnMode get androidNcnnMode;@JsonKey(fromJson: _readAndroidNcnnNoise) AndroidNcnnNoise get androidNcnnNoise;@JsonKey(fromJson: _readAndroidNcnnMode) AndroidNcnnMode get desktopNcnnMode;@JsonKey(fromJson: _readAndroidNcnnNoise) AndroidNcnnNoise get desktopNcnnNoise; bool get ohosUseCpu;
/// Create a copy of LocalRealSrPreference
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalRealSrPreferenceCopyWith<LocalRealSrPreference> get copyWith => _$LocalRealSrPreferenceCopyWithImpl<LocalRealSrPreference>(this as LocalRealSrPreference, _$identity);

  /// Serializes this LocalRealSrPreference to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as LocalRealSrPreference;
  properties
    ..add(DiagnosticsProperty('type', 'LocalRealSrPreference'))
    ..add(DiagnosticsProperty('autoUpscale', _this.autoUpscale))..add(DiagnosticsProperty('resolutionThreshold', _this.resolutionThreshold))..add(DiagnosticsProperty('concurrency', _this.concurrency))..add(DiagnosticsProperty('tileSize', _this.tileSize))..add(DiagnosticsProperty('noiseLevel', _this.noiseLevel))..add(DiagnosticsProperty('coreMlFamilyId', _this.coreMlFamilyId))..add(DiagnosticsProperty('coreMlVariantFileName', _this.coreMlVariantFileName))..add(DiagnosticsProperty('androidNcnnMode', _this.androidNcnnMode))..add(DiagnosticsProperty('androidNcnnNoise', _this.androidNcnnNoise))..add(DiagnosticsProperty('desktopNcnnMode', _this.desktopNcnnMode))..add(DiagnosticsProperty('desktopNcnnNoise', _this.desktopNcnnNoise))..add(DiagnosticsProperty('ohosUseCpu', _this.ohosUseCpu));
}

@override
bool operator ==(Object other) {
  final _this = this as LocalRealSrPreference;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalRealSrPreference&&(identical(other.autoUpscale, _this.autoUpscale) || other.autoUpscale == _this.autoUpscale)&&(identical(other.resolutionThreshold, _this.resolutionThreshold) || other.resolutionThreshold == _this.resolutionThreshold)&&(identical(other.concurrency, _this.concurrency) || other.concurrency == _this.concurrency)&&(identical(other.tileSize, _this.tileSize) || other.tileSize == _this.tileSize)&&(identical(other.noiseLevel, _this.noiseLevel) || other.noiseLevel == _this.noiseLevel)&&(identical(other.coreMlFamilyId, _this.coreMlFamilyId) || other.coreMlFamilyId == _this.coreMlFamilyId)&&(identical(other.coreMlVariantFileName, _this.coreMlVariantFileName) || other.coreMlVariantFileName == _this.coreMlVariantFileName)&&(identical(other.androidNcnnMode, _this.androidNcnnMode) || other.androidNcnnMode == _this.androidNcnnMode)&&(identical(other.androidNcnnNoise, _this.androidNcnnNoise) || other.androidNcnnNoise == _this.androidNcnnNoise)&&(identical(other.desktopNcnnMode, _this.desktopNcnnMode) || other.desktopNcnnMode == _this.desktopNcnnMode)&&(identical(other.desktopNcnnNoise, _this.desktopNcnnNoise) || other.desktopNcnnNoise == _this.desktopNcnnNoise)&&(identical(other.ohosUseCpu, _this.ohosUseCpu) || other.ohosUseCpu == _this.ohosUseCpu));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LocalRealSrPreference;
  return Object.hash(runtimeType,_this.autoUpscale,_this.resolutionThreshold,_this.concurrency,_this.tileSize,_this.noiseLevel,_this.coreMlFamilyId,_this.coreMlVariantFileName,_this.androidNcnnMode,_this.androidNcnnNoise,_this.desktopNcnnMode,_this.desktopNcnnNoise,_this.ohosUseCpu);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as LocalRealSrPreference;
  return 'LocalRealSrPreference(autoUpscale: ${_this.autoUpscale}, resolutionThreshold: ${_this.resolutionThreshold}, concurrency: ${_this.concurrency}, tileSize: ${_this.tileSize}, noiseLevel: ${_this.noiseLevel}, coreMlFamilyId: ${_this.coreMlFamilyId}, coreMlVariantFileName: ${_this.coreMlVariantFileName}, androidNcnnMode: ${_this.androidNcnnMode}, androidNcnnNoise: ${_this.androidNcnnNoise}, desktopNcnnMode: ${_this.desktopNcnnMode}, desktopNcnnNoise: ${_this.desktopNcnnNoise}, ohosUseCpu: ${_this.ohosUseCpu})';
}


}

/// @nodoc
abstract mixin class $LocalRealSrPreferenceCopyWith<$Res>  {
  factory $LocalRealSrPreferenceCopyWith(LocalRealSrPreference value, $Res Function(LocalRealSrPreference) _then) = _$LocalRealSrPreferenceCopyWithImpl;
@useResult
$Res call({
 bool autoUpscale,@JsonKey(fromJson: _readResolutionThreshold) RealSrResolutionThreshold resolutionThreshold,@JsonKey(fromJson: _readConcurrency) int concurrency,@JsonKey(fromJson: _readTileSize) int tileSize,@JsonKey(fromJson: _readNoiseLevel) RealSrNoiseLevel noiseLevel,@JsonKey(fromJson: _readText) String coreMlFamilyId,@JsonKey(fromJson: _readText) String coreMlVariantFileName,@JsonKey(fromJson: _readAndroidNcnnMode) AndroidNcnnMode androidNcnnMode,@JsonKey(fromJson: _readAndroidNcnnNoise) AndroidNcnnNoise androidNcnnNoise,@JsonKey(fromJson: _readAndroidNcnnMode) AndroidNcnnMode desktopNcnnMode,@JsonKey(fromJson: _readAndroidNcnnNoise) AndroidNcnnNoise desktopNcnnNoise, bool ohosUseCpu
});




}
/// @nodoc
class _$LocalRealSrPreferenceCopyWithImpl<$Res>
    implements $LocalRealSrPreferenceCopyWith<$Res> {
  _$LocalRealSrPreferenceCopyWithImpl(this._self, this._then);

  final LocalRealSrPreference _self;
  final $Res Function(LocalRealSrPreference) _then;

/// Create a copy of LocalRealSrPreference
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? autoUpscale = null,Object? resolutionThreshold = null,Object? concurrency = null,Object? tileSize = null,Object? noiseLevel = null,Object? coreMlFamilyId = null,Object? coreMlVariantFileName = null,Object? androidNcnnMode = null,Object? androidNcnnNoise = null,Object? desktopNcnnMode = null,Object? desktopNcnnNoise = null,Object? ohosUseCpu = null,}) {
  return _then(LocalRealSrPreference(
autoUpscale: null == autoUpscale ? _self.autoUpscale : autoUpscale // ignore: cast_nullable_to_non_nullable
as bool,resolutionThreshold: null == resolutionThreshold ? _self.resolutionThreshold : resolutionThreshold // ignore: cast_nullable_to_non_nullable
as RealSrResolutionThreshold,concurrency: null == concurrency ? _self.concurrency : concurrency // ignore: cast_nullable_to_non_nullable
as int,tileSize: null == tileSize ? _self.tileSize : tileSize // ignore: cast_nullable_to_non_nullable
as int,noiseLevel: null == noiseLevel ? _self.noiseLevel : noiseLevel // ignore: cast_nullable_to_non_nullable
as RealSrNoiseLevel,coreMlFamilyId: null == coreMlFamilyId ? _self.coreMlFamilyId : coreMlFamilyId // ignore: cast_nullable_to_non_nullable
as String,coreMlVariantFileName: null == coreMlVariantFileName ? _self.coreMlVariantFileName : coreMlVariantFileName // ignore: cast_nullable_to_non_nullable
as String,androidNcnnMode: null == androidNcnnMode ? _self.androidNcnnMode : androidNcnnMode // ignore: cast_nullable_to_non_nullable
as AndroidNcnnMode,androidNcnnNoise: null == androidNcnnNoise ? _self.androidNcnnNoise : androidNcnnNoise // ignore: cast_nullable_to_non_nullable
as AndroidNcnnNoise,desktopNcnnMode: null == desktopNcnnMode ? _self.desktopNcnnMode : desktopNcnnMode // ignore: cast_nullable_to_non_nullable
as AndroidNcnnMode,desktopNcnnNoise: null == desktopNcnnNoise ? _self.desktopNcnnNoise : desktopNcnnNoise // ignore: cast_nullable_to_non_nullable
as AndroidNcnnNoise,ohosUseCpu: null == ohosUseCpu ? _self.ohosUseCpu : ohosUseCpu // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [LocalRealSrPreference].
extension LocalRealSrPreferencePatterns on LocalRealSrPreference {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalRealSrPreference value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalRealSrPreference() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalRealSrPreference value)  $default,){
final _that = this;
switch (_that) {
case _LocalRealSrPreference():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalRealSrPreference value)?  $default,){
final _that = this;
switch (_that) {
case _LocalRealSrPreference() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool autoUpscale, @JsonKey(fromJson: _readResolutionThreshold)  RealSrResolutionThreshold resolutionThreshold, @JsonKey(fromJson: _readConcurrency)  int concurrency, @JsonKey(fromJson: _readTileSize)  int tileSize, @JsonKey(fromJson: _readNoiseLevel)  RealSrNoiseLevel noiseLevel, @JsonKey(fromJson: _readText)  String coreMlFamilyId, @JsonKey(fromJson: _readText)  String coreMlVariantFileName, @JsonKey(fromJson: _readAndroidNcnnMode)  AndroidNcnnMode androidNcnnMode, @JsonKey(fromJson: _readAndroidNcnnNoise)  AndroidNcnnNoise androidNcnnNoise, @JsonKey(fromJson: _readAndroidNcnnMode)  AndroidNcnnMode desktopNcnnMode, @JsonKey(fromJson: _readAndroidNcnnNoise)  AndroidNcnnNoise desktopNcnnNoise,  bool ohosUseCpu)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalRealSrPreference() when $default != null:
return $default(_that.autoUpscale,_that.resolutionThreshold,_that.concurrency,_that.tileSize,_that.noiseLevel,_that.coreMlFamilyId,_that.coreMlVariantFileName,_that.androidNcnnMode,_that.androidNcnnNoise,_that.desktopNcnnMode,_that.desktopNcnnNoise,_that.ohosUseCpu);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool autoUpscale, @JsonKey(fromJson: _readResolutionThreshold)  RealSrResolutionThreshold resolutionThreshold, @JsonKey(fromJson: _readConcurrency)  int concurrency, @JsonKey(fromJson: _readTileSize)  int tileSize, @JsonKey(fromJson: _readNoiseLevel)  RealSrNoiseLevel noiseLevel, @JsonKey(fromJson: _readText)  String coreMlFamilyId, @JsonKey(fromJson: _readText)  String coreMlVariantFileName, @JsonKey(fromJson: _readAndroidNcnnMode)  AndroidNcnnMode androidNcnnMode, @JsonKey(fromJson: _readAndroidNcnnNoise)  AndroidNcnnNoise androidNcnnNoise, @JsonKey(fromJson: _readAndroidNcnnMode)  AndroidNcnnMode desktopNcnnMode, @JsonKey(fromJson: _readAndroidNcnnNoise)  AndroidNcnnNoise desktopNcnnNoise,  bool ohosUseCpu)  $default,) {final _that = this;
switch (_that) {
case _LocalRealSrPreference():
return $default(_that.autoUpscale,_that.resolutionThreshold,_that.concurrency,_that.tileSize,_that.noiseLevel,_that.coreMlFamilyId,_that.coreMlVariantFileName,_that.androidNcnnMode,_that.androidNcnnNoise,_that.desktopNcnnMode,_that.desktopNcnnNoise,_that.ohosUseCpu);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool autoUpscale, @JsonKey(fromJson: _readResolutionThreshold)  RealSrResolutionThreshold resolutionThreshold, @JsonKey(fromJson: _readConcurrency)  int concurrency, @JsonKey(fromJson: _readTileSize)  int tileSize, @JsonKey(fromJson: _readNoiseLevel)  RealSrNoiseLevel noiseLevel, @JsonKey(fromJson: _readText)  String coreMlFamilyId, @JsonKey(fromJson: _readText)  String coreMlVariantFileName, @JsonKey(fromJson: _readAndroidNcnnMode)  AndroidNcnnMode androidNcnnMode, @JsonKey(fromJson: _readAndroidNcnnNoise)  AndroidNcnnNoise androidNcnnNoise, @JsonKey(fromJson: _readAndroidNcnnMode)  AndroidNcnnMode desktopNcnnMode, @JsonKey(fromJson: _readAndroidNcnnNoise)  AndroidNcnnNoise desktopNcnnNoise,  bool ohosUseCpu)?  $default,) {final _that = this;
switch (_that) {
case _LocalRealSrPreference() when $default != null:
return $default(_that.autoUpscale,_that.resolutionThreshold,_that.concurrency,_that.tileSize,_that.noiseLevel,_that.coreMlFamilyId,_that.coreMlVariantFileName,_that.androidNcnnMode,_that.androidNcnnNoise,_that.desktopNcnnMode,_that.desktopNcnnNoise,_that.ohosUseCpu);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LocalRealSrPreference extends LocalRealSrPreference with DiagnosticableTreeMixin {
  const _LocalRealSrPreference({this.autoUpscale = false, @JsonKey(fromJson: _readResolutionThreshold) this.resolutionThreshold = RealSrResolutionThreshold.p720, @JsonKey(fromJson: _readConcurrency) this.concurrency = 0, @JsonKey(fromJson: _readTileSize) this.tileSize = defaultRealSrTileSize, @JsonKey(fromJson: _readNoiseLevel) this.noiseLevel = RealSrNoiseLevel.conservative, @JsonKey(fromJson: _readText) this.coreMlFamilyId = '', @JsonKey(fromJson: _readText) this.coreMlVariantFileName = '', @JsonKey(fromJson: _readAndroidNcnnMode) this.androidNcnnMode = AndroidNcnnModelConfig.defaultMode, @JsonKey(fromJson: _readAndroidNcnnNoise) this.androidNcnnNoise = AndroidNcnnModelConfig.defaultNoise, @JsonKey(fromJson: _readAndroidNcnnMode) this.desktopNcnnMode = AndroidNcnnModelConfig.defaultMode, @JsonKey(fromJson: _readAndroidNcnnNoise) this.desktopNcnnNoise = AndroidNcnnModelConfig.defaultNoise, this.ohosUseCpu = false}): super._();
  factory _LocalRealSrPreference.fromJson(Map<String, dynamic> json) => _$LocalRealSrPreferenceFromJson(json);

@override@JsonKey() final  bool autoUpscale;
@override@JsonKey(fromJson: _readResolutionThreshold) final  RealSrResolutionThreshold resolutionThreshold;
/// 并发数；0 表示沿用当前平台推荐值。
@override@JsonKey(fromJson: _readConcurrency) final  int concurrency;
@override@JsonKey(fromJson: _readTileSize) final  int tileSize;
@override@JsonKey(fromJson: _readNoiseLevel) final  RealSrNoiseLevel noiseLevel;
/// CoreML 模型族 id；空串表示默认族。
@override@JsonKey(fromJson: _readText) final  String coreMlFamilyId;
/// CoreML 模型变体文件名；空串表示该族第一个变体。
@override@JsonKey(fromJson: _readText) final  String coreMlVariantFileName;
@override@JsonKey(fromJson: _readAndroidNcnnMode) final  AndroidNcnnMode androidNcnnMode;
@override@JsonKey(fromJson: _readAndroidNcnnNoise) final  AndroidNcnnNoise androidNcnnNoise;
@override@JsonKey(fromJson: _readAndroidNcnnMode) final  AndroidNcnnMode desktopNcnnMode;
@override@JsonKey(fromJson: _readAndroidNcnnNoise) final  AndroidNcnnNoise desktopNcnnNoise;
@override@JsonKey() final  bool ohosUseCpu;

/// Create a copy of LocalRealSrPreference
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalRealSrPreferenceCopyWith<_LocalRealSrPreference> get copyWith => __$LocalRealSrPreferenceCopyWithImpl<_LocalRealSrPreference>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LocalRealSrPreferenceToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'LocalRealSrPreference'))
    ..add(DiagnosticsProperty('autoUpscale', autoUpscale))..add(DiagnosticsProperty('resolutionThreshold', resolutionThreshold))..add(DiagnosticsProperty('concurrency', concurrency))..add(DiagnosticsProperty('tileSize', tileSize))..add(DiagnosticsProperty('noiseLevel', noiseLevel))..add(DiagnosticsProperty('coreMlFamilyId', coreMlFamilyId))..add(DiagnosticsProperty('coreMlVariantFileName', coreMlVariantFileName))..add(DiagnosticsProperty('androidNcnnMode', androidNcnnMode))..add(DiagnosticsProperty('androidNcnnNoise', androidNcnnNoise))..add(DiagnosticsProperty('desktopNcnnMode', desktopNcnnMode))..add(DiagnosticsProperty('desktopNcnnNoise', desktopNcnnNoise))..add(DiagnosticsProperty('ohosUseCpu', ohosUseCpu));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalRealSrPreference&&(identical(other.autoUpscale, autoUpscale) || other.autoUpscale == autoUpscale)&&(identical(other.resolutionThreshold, resolutionThreshold) || other.resolutionThreshold == resolutionThreshold)&&(identical(other.concurrency, concurrency) || other.concurrency == concurrency)&&(identical(other.tileSize, tileSize) || other.tileSize == tileSize)&&(identical(other.noiseLevel, noiseLevel) || other.noiseLevel == noiseLevel)&&(identical(other.coreMlFamilyId, coreMlFamilyId) || other.coreMlFamilyId == coreMlFamilyId)&&(identical(other.coreMlVariantFileName, coreMlVariantFileName) || other.coreMlVariantFileName == coreMlVariantFileName)&&(identical(other.androidNcnnMode, androidNcnnMode) || other.androidNcnnMode == androidNcnnMode)&&(identical(other.androidNcnnNoise, androidNcnnNoise) || other.androidNcnnNoise == androidNcnnNoise)&&(identical(other.desktopNcnnMode, desktopNcnnMode) || other.desktopNcnnMode == desktopNcnnMode)&&(identical(other.desktopNcnnNoise, desktopNcnnNoise) || other.desktopNcnnNoise == desktopNcnnNoise)&&(identical(other.ohosUseCpu, ohosUseCpu) || other.ohosUseCpu == ohosUseCpu));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,autoUpscale,resolutionThreshold,concurrency,tileSize,noiseLevel,coreMlFamilyId,coreMlVariantFileName,androidNcnnMode,androidNcnnNoise,desktopNcnnMode,desktopNcnnNoise,ohosUseCpu);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'LocalRealSrPreference(autoUpscale: $autoUpscale, resolutionThreshold: $resolutionThreshold, concurrency: $concurrency, tileSize: $tileSize, noiseLevel: $noiseLevel, coreMlFamilyId: $coreMlFamilyId, coreMlVariantFileName: $coreMlVariantFileName, androidNcnnMode: $androidNcnnMode, androidNcnnNoise: $androidNcnnNoise, desktopNcnnMode: $desktopNcnnMode, desktopNcnnNoise: $desktopNcnnNoise, ohosUseCpu: $ohosUseCpu)';
}


}

/// @nodoc
abstract mixin class _$LocalRealSrPreferenceCopyWith<$Res> implements $LocalRealSrPreferenceCopyWith<$Res> {
  factory _$LocalRealSrPreferenceCopyWith(_LocalRealSrPreference value, $Res Function(_LocalRealSrPreference) _then) = __$LocalRealSrPreferenceCopyWithImpl;
@override @useResult
$Res call({
 bool autoUpscale,@JsonKey(fromJson: _readResolutionThreshold) RealSrResolutionThreshold resolutionThreshold,@JsonKey(fromJson: _readConcurrency) int concurrency,@JsonKey(fromJson: _readTileSize) int tileSize,@JsonKey(fromJson: _readNoiseLevel) RealSrNoiseLevel noiseLevel,@JsonKey(fromJson: _readText) String coreMlFamilyId,@JsonKey(fromJson: _readText) String coreMlVariantFileName,@JsonKey(fromJson: _readAndroidNcnnMode) AndroidNcnnMode androidNcnnMode,@JsonKey(fromJson: _readAndroidNcnnNoise) AndroidNcnnNoise androidNcnnNoise,@JsonKey(fromJson: _readAndroidNcnnMode) AndroidNcnnMode desktopNcnnMode,@JsonKey(fromJson: _readAndroidNcnnNoise) AndroidNcnnNoise desktopNcnnNoise, bool ohosUseCpu
});




}
/// @nodoc
class __$LocalRealSrPreferenceCopyWithImpl<$Res>
    implements _$LocalRealSrPreferenceCopyWith<$Res> {
  __$LocalRealSrPreferenceCopyWithImpl(this._self, this._then);

  final _LocalRealSrPreference _self;
  final $Res Function(_LocalRealSrPreference) _then;

/// Create a copy of LocalRealSrPreference
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? autoUpscale = null,Object? resolutionThreshold = null,Object? concurrency = null,Object? tileSize = null,Object? noiseLevel = null,Object? coreMlFamilyId = null,Object? coreMlVariantFileName = null,Object? androidNcnnMode = null,Object? androidNcnnNoise = null,Object? desktopNcnnMode = null,Object? desktopNcnnNoise = null,Object? ohosUseCpu = null,}) {
  return _then(_LocalRealSrPreference(
autoUpscale: null == autoUpscale ? _self.autoUpscale : autoUpscale // ignore: cast_nullable_to_non_nullable
as bool,resolutionThreshold: null == resolutionThreshold ? _self.resolutionThreshold : resolutionThreshold // ignore: cast_nullable_to_non_nullable
as RealSrResolutionThreshold,concurrency: null == concurrency ? _self.concurrency : concurrency // ignore: cast_nullable_to_non_nullable
as int,tileSize: null == tileSize ? _self.tileSize : tileSize // ignore: cast_nullable_to_non_nullable
as int,noiseLevel: null == noiseLevel ? _self.noiseLevel : noiseLevel // ignore: cast_nullable_to_non_nullable
as RealSrNoiseLevel,coreMlFamilyId: null == coreMlFamilyId ? _self.coreMlFamilyId : coreMlFamilyId // ignore: cast_nullable_to_non_nullable
as String,coreMlVariantFileName: null == coreMlVariantFileName ? _self.coreMlVariantFileName : coreMlVariantFileName // ignore: cast_nullable_to_non_nullable
as String,androidNcnnMode: null == androidNcnnMode ? _self.androidNcnnMode : androidNcnnMode // ignore: cast_nullable_to_non_nullable
as AndroidNcnnMode,androidNcnnNoise: null == androidNcnnNoise ? _self.androidNcnnNoise : androidNcnnNoise // ignore: cast_nullable_to_non_nullable
as AndroidNcnnNoise,desktopNcnnMode: null == desktopNcnnMode ? _self.desktopNcnnMode : desktopNcnnMode // ignore: cast_nullable_to_non_nullable
as AndroidNcnnMode,desktopNcnnNoise: null == desktopNcnnNoise ? _self.desktopNcnnNoise : desktopNcnnNoise // ignore: cast_nullable_to_non_nullable
as AndroidNcnnNoise,ohosUseCpu: null == ohosUseCpu ? _self.ohosUseCpu : ohosUseCpu // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$LocalUpdatePreference implements DiagnosticableTreeMixin {

/// 「一周内不再提醒」截止时间（毫秒时间戳）；0 表示没有静默期。
@JsonKey(fromJson: _readSnoozeUntilMs) int get snoozeUntilMs;/// 已查看过更新日志的版本号；空串表示没有。
@JsonKey(fromJson: _readText) String get changelogSeenVersion;
/// Create a copy of LocalUpdatePreference
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalUpdatePreferenceCopyWith<LocalUpdatePreference> get copyWith => _$LocalUpdatePreferenceCopyWithImpl<LocalUpdatePreference>(this as LocalUpdatePreference, _$identity);

  /// Serializes this LocalUpdatePreference to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as LocalUpdatePreference;
  properties
    ..add(DiagnosticsProperty('type', 'LocalUpdatePreference'))
    ..add(DiagnosticsProperty('snoozeUntilMs', _this.snoozeUntilMs))..add(DiagnosticsProperty('changelogSeenVersion', _this.changelogSeenVersion));
}

@override
bool operator ==(Object other) {
  final _this = this as LocalUpdatePreference;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalUpdatePreference&&(identical(other.snoozeUntilMs, _this.snoozeUntilMs) || other.snoozeUntilMs == _this.snoozeUntilMs)&&(identical(other.changelogSeenVersion, _this.changelogSeenVersion) || other.changelogSeenVersion == _this.changelogSeenVersion));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LocalUpdatePreference;
  return Object.hash(runtimeType,_this.snoozeUntilMs,_this.changelogSeenVersion);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as LocalUpdatePreference;
  return 'LocalUpdatePreference(snoozeUntilMs: ${_this.snoozeUntilMs}, changelogSeenVersion: ${_this.changelogSeenVersion})';
}


}

/// @nodoc
abstract mixin class $LocalUpdatePreferenceCopyWith<$Res>  {
  factory $LocalUpdatePreferenceCopyWith(LocalUpdatePreference value, $Res Function(LocalUpdatePreference) _then) = _$LocalUpdatePreferenceCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _readSnoozeUntilMs) int snoozeUntilMs,@JsonKey(fromJson: _readText) String changelogSeenVersion
});




}
/// @nodoc
class _$LocalUpdatePreferenceCopyWithImpl<$Res>
    implements $LocalUpdatePreferenceCopyWith<$Res> {
  _$LocalUpdatePreferenceCopyWithImpl(this._self, this._then);

  final LocalUpdatePreference _self;
  final $Res Function(LocalUpdatePreference) _then;

/// Create a copy of LocalUpdatePreference
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? snoozeUntilMs = null,Object? changelogSeenVersion = null,}) {
  return _then(LocalUpdatePreference(
snoozeUntilMs: null == snoozeUntilMs ? _self.snoozeUntilMs : snoozeUntilMs // ignore: cast_nullable_to_non_nullable
as int,changelogSeenVersion: null == changelogSeenVersion ? _self.changelogSeenVersion : changelogSeenVersion // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [LocalUpdatePreference].
extension LocalUpdatePreferencePatterns on LocalUpdatePreference {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalUpdatePreference value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalUpdatePreference() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalUpdatePreference value)  $default,){
final _that = this;
switch (_that) {
case _LocalUpdatePreference():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalUpdatePreference value)?  $default,){
final _that = this;
switch (_that) {
case _LocalUpdatePreference() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _readSnoozeUntilMs)  int snoozeUntilMs, @JsonKey(fromJson: _readText)  String changelogSeenVersion)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalUpdatePreference() when $default != null:
return $default(_that.snoozeUntilMs,_that.changelogSeenVersion);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _readSnoozeUntilMs)  int snoozeUntilMs, @JsonKey(fromJson: _readText)  String changelogSeenVersion)  $default,) {final _that = this;
switch (_that) {
case _LocalUpdatePreference():
return $default(_that.snoozeUntilMs,_that.changelogSeenVersion);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _readSnoozeUntilMs)  int snoozeUntilMs, @JsonKey(fromJson: _readText)  String changelogSeenVersion)?  $default,) {final _that = this;
switch (_that) {
case _LocalUpdatePreference() when $default != null:
return $default(_that.snoozeUntilMs,_that.changelogSeenVersion);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LocalUpdatePreference extends LocalUpdatePreference with DiagnosticableTreeMixin {
  const _LocalUpdatePreference({@JsonKey(fromJson: _readSnoozeUntilMs) this.snoozeUntilMs = 0, @JsonKey(fromJson: _readText) this.changelogSeenVersion = ''}): super._();
  factory _LocalUpdatePreference.fromJson(Map<String, dynamic> json) => _$LocalUpdatePreferenceFromJson(json);

/// 「一周内不再提醒」截止时间（毫秒时间戳）；0 表示没有静默期。
@override@JsonKey(fromJson: _readSnoozeUntilMs) final  int snoozeUntilMs;
/// 已查看过更新日志的版本号；空串表示没有。
@override@JsonKey(fromJson: _readText) final  String changelogSeenVersion;

/// Create a copy of LocalUpdatePreference
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalUpdatePreferenceCopyWith<_LocalUpdatePreference> get copyWith => __$LocalUpdatePreferenceCopyWithImpl<_LocalUpdatePreference>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LocalUpdatePreferenceToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'LocalUpdatePreference'))
    ..add(DiagnosticsProperty('snoozeUntilMs', snoozeUntilMs))..add(DiagnosticsProperty('changelogSeenVersion', changelogSeenVersion));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalUpdatePreference&&(identical(other.snoozeUntilMs, snoozeUntilMs) || other.snoozeUntilMs == snoozeUntilMs)&&(identical(other.changelogSeenVersion, changelogSeenVersion) || other.changelogSeenVersion == changelogSeenVersion));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,snoozeUntilMs,changelogSeenVersion);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'LocalUpdatePreference(snoozeUntilMs: $snoozeUntilMs, changelogSeenVersion: $changelogSeenVersion)';
}


}

/// @nodoc
abstract mixin class _$LocalUpdatePreferenceCopyWith<$Res> implements $LocalUpdatePreferenceCopyWith<$Res> {
  factory _$LocalUpdatePreferenceCopyWith(_LocalUpdatePreference value, $Res Function(_LocalUpdatePreference) _then) = __$LocalUpdatePreferenceCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _readSnoozeUntilMs) int snoozeUntilMs,@JsonKey(fromJson: _readText) String changelogSeenVersion
});




}
/// @nodoc
class __$LocalUpdatePreferenceCopyWithImpl<$Res>
    implements _$LocalUpdatePreferenceCopyWith<$Res> {
  __$LocalUpdatePreferenceCopyWithImpl(this._self, this._then);

  final _LocalUpdatePreference _self;
  final $Res Function(_LocalUpdatePreference) _then;

/// Create a copy of LocalUpdatePreference
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? snoozeUntilMs = null,Object? changelogSeenVersion = null,}) {
  return _then(_LocalUpdatePreference(
snoozeUntilMs: null == snoozeUntilMs ? _self.snoozeUntilMs : snoozeUntilMs // ignore: cast_nullable_to_non_nullable
as int,changelogSeenVersion: null == changelogSeenVersion ? _self.changelogSeenVersion : changelogSeenVersion // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$LocalDesktopWindowPreference implements DiagnosticableTreeMixin {

 bool get maximized;@JsonKey(fromJson: _readDesktopCloseBehavior) DesktopCloseBehavior get closeBehavior;
/// Create a copy of LocalDesktopWindowPreference
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalDesktopWindowPreferenceCopyWith<LocalDesktopWindowPreference> get copyWith => _$LocalDesktopWindowPreferenceCopyWithImpl<LocalDesktopWindowPreference>(this as LocalDesktopWindowPreference, _$identity);

  /// Serializes this LocalDesktopWindowPreference to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as LocalDesktopWindowPreference;
  properties
    ..add(DiagnosticsProperty('type', 'LocalDesktopWindowPreference'))
    ..add(DiagnosticsProperty('maximized', _this.maximized))..add(DiagnosticsProperty('closeBehavior', _this.closeBehavior));
}

@override
bool operator ==(Object other) {
  final _this = this as LocalDesktopWindowPreference;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalDesktopWindowPreference&&(identical(other.maximized, _this.maximized) || other.maximized == _this.maximized)&&(identical(other.closeBehavior, _this.closeBehavior) || other.closeBehavior == _this.closeBehavior));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LocalDesktopWindowPreference;
  return Object.hash(runtimeType,_this.maximized,_this.closeBehavior);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as LocalDesktopWindowPreference;
  return 'LocalDesktopWindowPreference(maximized: ${_this.maximized}, closeBehavior: ${_this.closeBehavior})';
}


}

/// @nodoc
abstract mixin class $LocalDesktopWindowPreferenceCopyWith<$Res>  {
  factory $LocalDesktopWindowPreferenceCopyWith(LocalDesktopWindowPreference value, $Res Function(LocalDesktopWindowPreference) _then) = _$LocalDesktopWindowPreferenceCopyWithImpl;
@useResult
$Res call({
 bool maximized,@JsonKey(fromJson: _readDesktopCloseBehavior) DesktopCloseBehavior closeBehavior
});




}
/// @nodoc
class _$LocalDesktopWindowPreferenceCopyWithImpl<$Res>
    implements $LocalDesktopWindowPreferenceCopyWith<$Res> {
  _$LocalDesktopWindowPreferenceCopyWithImpl(this._self, this._then);

  final LocalDesktopWindowPreference _self;
  final $Res Function(LocalDesktopWindowPreference) _then;

/// Create a copy of LocalDesktopWindowPreference
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? maximized = null,Object? closeBehavior = null,}) {
  return _then(LocalDesktopWindowPreference(
maximized: null == maximized ? _self.maximized : maximized // ignore: cast_nullable_to_non_nullable
as bool,closeBehavior: null == closeBehavior ? _self.closeBehavior : closeBehavior // ignore: cast_nullable_to_non_nullable
as DesktopCloseBehavior,
  ));
}

}


/// Adds pattern-matching-related methods to [LocalDesktopWindowPreference].
extension LocalDesktopWindowPreferencePatterns on LocalDesktopWindowPreference {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalDesktopWindowPreference value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalDesktopWindowPreference() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalDesktopWindowPreference value)  $default,){
final _that = this;
switch (_that) {
case _LocalDesktopWindowPreference():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalDesktopWindowPreference value)?  $default,){
final _that = this;
switch (_that) {
case _LocalDesktopWindowPreference() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool maximized, @JsonKey(fromJson: _readDesktopCloseBehavior)  DesktopCloseBehavior closeBehavior)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalDesktopWindowPreference() when $default != null:
return $default(_that.maximized,_that.closeBehavior);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool maximized, @JsonKey(fromJson: _readDesktopCloseBehavior)  DesktopCloseBehavior closeBehavior)  $default,) {final _that = this;
switch (_that) {
case _LocalDesktopWindowPreference():
return $default(_that.maximized,_that.closeBehavior);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool maximized, @JsonKey(fromJson: _readDesktopCloseBehavior)  DesktopCloseBehavior closeBehavior)?  $default,) {final _that = this;
switch (_that) {
case _LocalDesktopWindowPreference() when $default != null:
return $default(_that.maximized,_that.closeBehavior);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LocalDesktopWindowPreference with DiagnosticableTreeMixin implements LocalDesktopWindowPreference {
  const _LocalDesktopWindowPreference({this.maximized = false, @JsonKey(fromJson: _readDesktopCloseBehavior) this.closeBehavior = DesktopCloseBehavior.ask});
  factory _LocalDesktopWindowPreference.fromJson(Map<String, dynamic> json) => _$LocalDesktopWindowPreferenceFromJson(json);

@override@JsonKey() final  bool maximized;
@override@JsonKey(fromJson: _readDesktopCloseBehavior) final  DesktopCloseBehavior closeBehavior;

/// Create a copy of LocalDesktopWindowPreference
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalDesktopWindowPreferenceCopyWith<_LocalDesktopWindowPreference> get copyWith => __$LocalDesktopWindowPreferenceCopyWithImpl<_LocalDesktopWindowPreference>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LocalDesktopWindowPreferenceToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'LocalDesktopWindowPreference'))
    ..add(DiagnosticsProperty('maximized', maximized))..add(DiagnosticsProperty('closeBehavior', closeBehavior));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalDesktopWindowPreference&&(identical(other.maximized, maximized) || other.maximized == maximized)&&(identical(other.closeBehavior, closeBehavior) || other.closeBehavior == closeBehavior));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,maximized,closeBehavior);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'LocalDesktopWindowPreference(maximized: $maximized, closeBehavior: $closeBehavior)';
}


}

/// @nodoc
abstract mixin class _$LocalDesktopWindowPreferenceCopyWith<$Res> implements $LocalDesktopWindowPreferenceCopyWith<$Res> {
  factory _$LocalDesktopWindowPreferenceCopyWith(_LocalDesktopWindowPreference value, $Res Function(_LocalDesktopWindowPreference) _then) = __$LocalDesktopWindowPreferenceCopyWithImpl;
@override @useResult
$Res call({
 bool maximized,@JsonKey(fromJson: _readDesktopCloseBehavior) DesktopCloseBehavior closeBehavior
});




}
/// @nodoc
class __$LocalDesktopWindowPreferenceCopyWithImpl<$Res>
    implements _$LocalDesktopWindowPreferenceCopyWith<$Res> {
  __$LocalDesktopWindowPreferenceCopyWithImpl(this._self, this._then);

  final _LocalDesktopWindowPreference _self;
  final $Res Function(_LocalDesktopWindowPreference) _then;

/// Create a copy of LocalDesktopWindowPreference
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? maximized = null,Object? closeBehavior = null,}) {
  return _then(_LocalDesktopWindowPreference(
maximized: null == maximized ? _self.maximized : maximized // ignore: cast_nullable_to_non_nullable
as bool,closeBehavior: null == closeBehavior ? _self.closeBehavior : closeBehavior // ignore: cast_nullable_to_non_nullable
as DesktopCloseBehavior,
  ));
}


}


/// @nodoc
mixin _$LocalFontPreference implements DiagnosticableTreeMixin {

/// 字重（100-900）到字体文件路径。
@JsonKey(fromJson: _readFontPaths, toJson: _writeFontPaths) Map<int, String> get profilePaths;
/// Create a copy of LocalFontPreference
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalFontPreferenceCopyWith<LocalFontPreference> get copyWith => _$LocalFontPreferenceCopyWithImpl<LocalFontPreference>(this as LocalFontPreference, _$identity);

  /// Serializes this LocalFontPreference to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as LocalFontPreference;
  properties
    ..add(DiagnosticsProperty('type', 'LocalFontPreference'))
    ..add(DiagnosticsProperty('profilePaths', _this.profilePaths));
}

@override
bool operator ==(Object other) {
  final _this = this as LocalFontPreference;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalFontPreference&&const DeepCollectionEquality().equals(other.profilePaths, _this.profilePaths));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LocalFontPreference;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.profilePaths));
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as LocalFontPreference;
  return 'LocalFontPreference(profilePaths: ${_this.profilePaths})';
}


}

/// @nodoc
abstract mixin class $LocalFontPreferenceCopyWith<$Res>  {
  factory $LocalFontPreferenceCopyWith(LocalFontPreference value, $Res Function(LocalFontPreference) _then) = _$LocalFontPreferenceCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _readFontPaths, toJson: _writeFontPaths) Map<int, String> profilePaths
});




}
/// @nodoc
class _$LocalFontPreferenceCopyWithImpl<$Res>
    implements $LocalFontPreferenceCopyWith<$Res> {
  _$LocalFontPreferenceCopyWithImpl(this._self, this._then);

  final LocalFontPreference _self;
  final $Res Function(LocalFontPreference) _then;

/// Create a copy of LocalFontPreference
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? profilePaths = null,}) {
  return _then(LocalFontPreference(
profilePaths: null == profilePaths ? _self.profilePaths : profilePaths // ignore: cast_nullable_to_non_nullable
as Map<int, String>,
  ));
}

}


/// Adds pattern-matching-related methods to [LocalFontPreference].
extension LocalFontPreferencePatterns on LocalFontPreference {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalFontPreference value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalFontPreference() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalFontPreference value)  $default,){
final _that = this;
switch (_that) {
case _LocalFontPreference():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalFontPreference value)?  $default,){
final _that = this;
switch (_that) {
case _LocalFontPreference() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _readFontPaths, toJson: _writeFontPaths)  Map<int, String> profilePaths)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalFontPreference() when $default != null:
return $default(_that.profilePaths);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _readFontPaths, toJson: _writeFontPaths)  Map<int, String> profilePaths)  $default,) {final _that = this;
switch (_that) {
case _LocalFontPreference():
return $default(_that.profilePaths);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _readFontPaths, toJson: _writeFontPaths)  Map<int, String> profilePaths)?  $default,) {final _that = this;
switch (_that) {
case _LocalFontPreference() when $default != null:
return $default(_that.profilePaths);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LocalFontPreference extends LocalFontPreference with DiagnosticableTreeMixin {
  const _LocalFontPreference({@JsonKey(fromJson: _readFontPaths, toJson: _writeFontPaths)  Map<int, String> profilePaths = const <int, String>{}}): _profilePaths = profilePaths,super._();
  factory _LocalFontPreference.fromJson(Map<String, dynamic> json) => _$LocalFontPreferenceFromJson(json);

/// 字重（100-900）到字体文件路径。
 final  Map<int, String> _profilePaths;
/// 字重（100-900）到字体文件路径。
@override@JsonKey(fromJson: _readFontPaths, toJson: _writeFontPaths) Map<int, String> get profilePaths {
  if (_profilePaths is EqualUnmodifiableMapView) return _profilePaths;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_profilePaths);
}


/// Create a copy of LocalFontPreference
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalFontPreferenceCopyWith<_LocalFontPreference> get copyWith => __$LocalFontPreferenceCopyWithImpl<_LocalFontPreference>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LocalFontPreferenceToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'LocalFontPreference'))
    ..add(DiagnosticsProperty('profilePaths', profilePaths));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalFontPreference&&const DeepCollectionEquality().equals(other.profilePaths, _profilePaths));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_profilePaths));
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'LocalFontPreference(profilePaths: $profilePaths)';
}


}

/// @nodoc
abstract mixin class _$LocalFontPreferenceCopyWith<$Res> implements $LocalFontPreferenceCopyWith<$Res> {
  factory _$LocalFontPreferenceCopyWith(_LocalFontPreference value, $Res Function(_LocalFontPreference) _then) = __$LocalFontPreferenceCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _readFontPaths, toJson: _writeFontPaths) Map<int, String> profilePaths
});




}
/// @nodoc
class __$LocalFontPreferenceCopyWithImpl<$Res>
    implements _$LocalFontPreferenceCopyWith<$Res> {
  __$LocalFontPreferenceCopyWithImpl(this._self, this._then);

  final _LocalFontPreference _self;
  final $Res Function(_LocalFontPreference) _then;

/// Create a copy of LocalFontPreference
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? profilePaths = null,}) {
  return _then(_LocalFontPreference(
profilePaths: null == profilePaths ? _self._profilePaths : profilePaths // ignore: cast_nullable_to_non_nullable
as Map<int, String>,
  ));
}


}


/// @nodoc
mixin _$LocalSyncPreference implements DiagnosticableTreeMixin {

/// 同步设置块元数据 JSON，由同步服务自己解析；空串表示没有。
@JsonKey(fromJson: _readText) String get settingsBlockMetaJson;
/// Create a copy of LocalSyncPreference
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalSyncPreferenceCopyWith<LocalSyncPreference> get copyWith => _$LocalSyncPreferenceCopyWithImpl<LocalSyncPreference>(this as LocalSyncPreference, _$identity);

  /// Serializes this LocalSyncPreference to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as LocalSyncPreference;
  properties
    ..add(DiagnosticsProperty('type', 'LocalSyncPreference'))
    ..add(DiagnosticsProperty('settingsBlockMetaJson', _this.settingsBlockMetaJson));
}

@override
bool operator ==(Object other) {
  final _this = this as LocalSyncPreference;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalSyncPreference&&(identical(other.settingsBlockMetaJson, _this.settingsBlockMetaJson) || other.settingsBlockMetaJson == _this.settingsBlockMetaJson));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LocalSyncPreference;
  return Object.hash(runtimeType,_this.settingsBlockMetaJson);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as LocalSyncPreference;
  return 'LocalSyncPreference(settingsBlockMetaJson: ${_this.settingsBlockMetaJson})';
}


}

/// @nodoc
abstract mixin class $LocalSyncPreferenceCopyWith<$Res>  {
  factory $LocalSyncPreferenceCopyWith(LocalSyncPreference value, $Res Function(LocalSyncPreference) _then) = _$LocalSyncPreferenceCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _readText) String settingsBlockMetaJson
});




}
/// @nodoc
class _$LocalSyncPreferenceCopyWithImpl<$Res>
    implements $LocalSyncPreferenceCopyWith<$Res> {
  _$LocalSyncPreferenceCopyWithImpl(this._self, this._then);

  final LocalSyncPreference _self;
  final $Res Function(LocalSyncPreference) _then;

/// Create a copy of LocalSyncPreference
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? settingsBlockMetaJson = null,}) {
  return _then(LocalSyncPreference(
settingsBlockMetaJson: null == settingsBlockMetaJson ? _self.settingsBlockMetaJson : settingsBlockMetaJson // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [LocalSyncPreference].
extension LocalSyncPreferencePatterns on LocalSyncPreference {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalSyncPreference value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalSyncPreference() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalSyncPreference value)  $default,){
final _that = this;
switch (_that) {
case _LocalSyncPreference():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalSyncPreference value)?  $default,){
final _that = this;
switch (_that) {
case _LocalSyncPreference() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _readText)  String settingsBlockMetaJson)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalSyncPreference() when $default != null:
return $default(_that.settingsBlockMetaJson);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _readText)  String settingsBlockMetaJson)  $default,) {final _that = this;
switch (_that) {
case _LocalSyncPreference():
return $default(_that.settingsBlockMetaJson);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _readText)  String settingsBlockMetaJson)?  $default,) {final _that = this;
switch (_that) {
case _LocalSyncPreference() when $default != null:
return $default(_that.settingsBlockMetaJson);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LocalSyncPreference extends LocalSyncPreference with DiagnosticableTreeMixin {
  const _LocalSyncPreference({@JsonKey(fromJson: _readText) this.settingsBlockMetaJson = ''}): super._();
  factory _LocalSyncPreference.fromJson(Map<String, dynamic> json) => _$LocalSyncPreferenceFromJson(json);

/// 同步设置块元数据 JSON，由同步服务自己解析；空串表示没有。
@override@JsonKey(fromJson: _readText) final  String settingsBlockMetaJson;

/// Create a copy of LocalSyncPreference
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalSyncPreferenceCopyWith<_LocalSyncPreference> get copyWith => __$LocalSyncPreferenceCopyWithImpl<_LocalSyncPreference>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LocalSyncPreferenceToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'LocalSyncPreference'))
    ..add(DiagnosticsProperty('settingsBlockMetaJson', settingsBlockMetaJson));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalSyncPreference&&(identical(other.settingsBlockMetaJson, settingsBlockMetaJson) || other.settingsBlockMetaJson == settingsBlockMetaJson));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,settingsBlockMetaJson);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'LocalSyncPreference(settingsBlockMetaJson: $settingsBlockMetaJson)';
}


}

/// @nodoc
abstract mixin class _$LocalSyncPreferenceCopyWith<$Res> implements $LocalSyncPreferenceCopyWith<$Res> {
  factory _$LocalSyncPreferenceCopyWith(_LocalSyncPreference value, $Res Function(_LocalSyncPreference) _then) = __$LocalSyncPreferenceCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _readText) String settingsBlockMetaJson
});




}
/// @nodoc
class __$LocalSyncPreferenceCopyWithImpl<$Res>
    implements _$LocalSyncPreferenceCopyWith<$Res> {
  __$LocalSyncPreferenceCopyWithImpl(this._self, this._then);

  final _LocalSyncPreference _self;
  final $Res Function(_LocalSyncPreference) _then;

/// Create a copy of LocalSyncPreference
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? settingsBlockMetaJson = null,}) {
  return _then(_LocalSyncPreference(
settingsBlockMetaJson: null == settingsBlockMetaJson ? _self.settingsBlockMetaJson : settingsBlockMetaJson // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$LocalSearchSubscriptionPreference implements DiagnosticableTreeMixin {

/// 首次订阅时「排序要选按时间从新到旧」的 5 秒强制提醒是否已完成。
/// 只有完整看完倒计时并确认才会置位，中途关闭对话框不置位。
 bool get sortReminderCompleted;
/// Create a copy of LocalSearchSubscriptionPreference
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalSearchSubscriptionPreferenceCopyWith<LocalSearchSubscriptionPreference> get copyWith => _$LocalSearchSubscriptionPreferenceCopyWithImpl<LocalSearchSubscriptionPreference>(this as LocalSearchSubscriptionPreference, _$identity);

  /// Serializes this LocalSearchSubscriptionPreference to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as LocalSearchSubscriptionPreference;
  properties
    ..add(DiagnosticsProperty('type', 'LocalSearchSubscriptionPreference'))
    ..add(DiagnosticsProperty('sortReminderCompleted', _this.sortReminderCompleted));
}

@override
bool operator ==(Object other) {
  final _this = this as LocalSearchSubscriptionPreference;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalSearchSubscriptionPreference&&(identical(other.sortReminderCompleted, _this.sortReminderCompleted) || other.sortReminderCompleted == _this.sortReminderCompleted));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LocalSearchSubscriptionPreference;
  return Object.hash(runtimeType,_this.sortReminderCompleted);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as LocalSearchSubscriptionPreference;
  return 'LocalSearchSubscriptionPreference(sortReminderCompleted: ${_this.sortReminderCompleted})';
}


}

/// @nodoc
abstract mixin class $LocalSearchSubscriptionPreferenceCopyWith<$Res>  {
  factory $LocalSearchSubscriptionPreferenceCopyWith(LocalSearchSubscriptionPreference value, $Res Function(LocalSearchSubscriptionPreference) _then) = _$LocalSearchSubscriptionPreferenceCopyWithImpl;
@useResult
$Res call({
 bool sortReminderCompleted
});




}
/// @nodoc
class _$LocalSearchSubscriptionPreferenceCopyWithImpl<$Res>
    implements $LocalSearchSubscriptionPreferenceCopyWith<$Res> {
  _$LocalSearchSubscriptionPreferenceCopyWithImpl(this._self, this._then);

  final LocalSearchSubscriptionPreference _self;
  final $Res Function(LocalSearchSubscriptionPreference) _then;

/// Create a copy of LocalSearchSubscriptionPreference
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? sortReminderCompleted = null,}) {
  return _then(LocalSearchSubscriptionPreference(
sortReminderCompleted: null == sortReminderCompleted ? _self.sortReminderCompleted : sortReminderCompleted // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [LocalSearchSubscriptionPreference].
extension LocalSearchSubscriptionPreferencePatterns on LocalSearchSubscriptionPreference {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalSearchSubscriptionPreference value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalSearchSubscriptionPreference() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalSearchSubscriptionPreference value)  $default,){
final _that = this;
switch (_that) {
case _LocalSearchSubscriptionPreference():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalSearchSubscriptionPreference value)?  $default,){
final _that = this;
switch (_that) {
case _LocalSearchSubscriptionPreference() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool sortReminderCompleted)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalSearchSubscriptionPreference() when $default != null:
return $default(_that.sortReminderCompleted);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool sortReminderCompleted)  $default,) {final _that = this;
switch (_that) {
case _LocalSearchSubscriptionPreference():
return $default(_that.sortReminderCompleted);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool sortReminderCompleted)?  $default,) {final _that = this;
switch (_that) {
case _LocalSearchSubscriptionPreference() when $default != null:
return $default(_that.sortReminderCompleted);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LocalSearchSubscriptionPreference extends LocalSearchSubscriptionPreference with DiagnosticableTreeMixin {
  const _LocalSearchSubscriptionPreference({this.sortReminderCompleted = false}): super._();
  factory _LocalSearchSubscriptionPreference.fromJson(Map<String, dynamic> json) => _$LocalSearchSubscriptionPreferenceFromJson(json);

/// 首次订阅时「排序要选按时间从新到旧」的 5 秒强制提醒是否已完成。
/// 只有完整看完倒计时并确认才会置位，中途关闭对话框不置位。
@override@JsonKey() final  bool sortReminderCompleted;

/// Create a copy of LocalSearchSubscriptionPreference
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalSearchSubscriptionPreferenceCopyWith<_LocalSearchSubscriptionPreference> get copyWith => __$LocalSearchSubscriptionPreferenceCopyWithImpl<_LocalSearchSubscriptionPreference>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LocalSearchSubscriptionPreferenceToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'LocalSearchSubscriptionPreference'))
    ..add(DiagnosticsProperty('sortReminderCompleted', sortReminderCompleted));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalSearchSubscriptionPreference&&(identical(other.sortReminderCompleted, sortReminderCompleted) || other.sortReminderCompleted == sortReminderCompleted));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,sortReminderCompleted);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'LocalSearchSubscriptionPreference(sortReminderCompleted: $sortReminderCompleted)';
}


}

/// @nodoc
abstract mixin class _$LocalSearchSubscriptionPreferenceCopyWith<$Res> implements $LocalSearchSubscriptionPreferenceCopyWith<$Res> {
  factory _$LocalSearchSubscriptionPreferenceCopyWith(_LocalSearchSubscriptionPreference value, $Res Function(_LocalSearchSubscriptionPreference) _then) = __$LocalSearchSubscriptionPreferenceCopyWithImpl;
@override @useResult
$Res call({
 bool sortReminderCompleted
});




}
/// @nodoc
class __$LocalSearchSubscriptionPreferenceCopyWithImpl<$Res>
    implements _$LocalSearchSubscriptionPreferenceCopyWith<$Res> {
  __$LocalSearchSubscriptionPreferenceCopyWithImpl(this._self, this._then);

  final _LocalSearchSubscriptionPreference _self;
  final $Res Function(_LocalSearchSubscriptionPreference) _then;

/// Create a copy of LocalSearchSubscriptionPreference
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? sortReminderCompleted = null,}) {
  return _then(_LocalSearchSubscriptionPreference(
sortReminderCompleted: null == sortReminderCompleted ? _self.sortReminderCompleted : sortReminderCompleted // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$LocalPreferenceState implements DiagnosticableTreeMixin {

@JsonKey(fromJson: _readBookshelf) LocalBookshelfPreference get bookshelf;@JsonKey(fromJson: _readWebtoon) LocalWebtoonPreference get webtoon;@JsonKey(fromJson: _readPluginHome) LocalPluginHomePreference get pluginHome;@JsonKey(fromJson: _readRealSr) LocalRealSrPreference get realSr;@JsonKey(fromJson: _readUpdate) LocalUpdatePreference get update;@JsonKey(fromJson: _readDesktopWindow) LocalDesktopWindowPreference get desktopWindow;@JsonKey(fromJson: _readFont) LocalFontPreference get font;@JsonKey(fromJson: _readSync) LocalSyncPreference get sync;@JsonKey(fromJson: _readSearchSubscription) LocalSearchSubscriptionPreference get searchSubscription;
/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalPreferenceStateCopyWith<LocalPreferenceState> get copyWith => _$LocalPreferenceStateCopyWithImpl<LocalPreferenceState>(this as LocalPreferenceState, _$identity);

  /// Serializes this LocalPreferenceState to a JSON map.
  Map<String, dynamic> toJson();

@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as LocalPreferenceState;
  properties
    ..add(DiagnosticsProperty('type', 'LocalPreferenceState'))
    ..add(DiagnosticsProperty('bookshelf', _this.bookshelf))..add(DiagnosticsProperty('webtoon', _this.webtoon))..add(DiagnosticsProperty('pluginHome', _this.pluginHome))..add(DiagnosticsProperty('realSr', _this.realSr))..add(DiagnosticsProperty('update', _this.update))..add(DiagnosticsProperty('desktopWindow', _this.desktopWindow))..add(DiagnosticsProperty('font', _this.font))..add(DiagnosticsProperty('sync', _this.sync))..add(DiagnosticsProperty('searchSubscription', _this.searchSubscription));
}

@override
bool operator ==(Object other) {
  final _this = this as LocalPreferenceState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalPreferenceState&&(identical(other.bookshelf, _this.bookshelf) || other.bookshelf == _this.bookshelf)&&(identical(other.webtoon, _this.webtoon) || other.webtoon == _this.webtoon)&&(identical(other.pluginHome, _this.pluginHome) || other.pluginHome == _this.pluginHome)&&(identical(other.realSr, _this.realSr) || other.realSr == _this.realSr)&&(identical(other.update, _this.update) || other.update == _this.update)&&(identical(other.desktopWindow, _this.desktopWindow) || other.desktopWindow == _this.desktopWindow)&&(identical(other.font, _this.font) || other.font == _this.font)&&(identical(other.sync, _this.sync) || other.sync == _this.sync)&&(identical(other.searchSubscription, _this.searchSubscription) || other.searchSubscription == _this.searchSubscription));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LocalPreferenceState;
  return Object.hash(runtimeType,_this.bookshelf,_this.webtoon,_this.pluginHome,_this.realSr,_this.update,_this.desktopWindow,_this.font,_this.sync,_this.searchSubscription);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as LocalPreferenceState;
  return 'LocalPreferenceState(bookshelf: ${_this.bookshelf}, webtoon: ${_this.webtoon}, pluginHome: ${_this.pluginHome}, realSr: ${_this.realSr}, update: ${_this.update}, desktopWindow: ${_this.desktopWindow}, font: ${_this.font}, sync: ${_this.sync}, searchSubscription: ${_this.searchSubscription})';
}


}

/// @nodoc
abstract mixin class $LocalPreferenceStateCopyWith<$Res>  {
  factory $LocalPreferenceStateCopyWith(LocalPreferenceState value, $Res Function(LocalPreferenceState) _then) = _$LocalPreferenceStateCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _readBookshelf) LocalBookshelfPreference bookshelf,@JsonKey(fromJson: _readWebtoon) LocalWebtoonPreference webtoon,@JsonKey(fromJson: _readPluginHome) LocalPluginHomePreference pluginHome,@JsonKey(fromJson: _readRealSr) LocalRealSrPreference realSr,@JsonKey(fromJson: _readUpdate) LocalUpdatePreference update,@JsonKey(fromJson: _readDesktopWindow) LocalDesktopWindowPreference desktopWindow,@JsonKey(fromJson: _readFont) LocalFontPreference font,@JsonKey(fromJson: _readSync) LocalSyncPreference sync,@JsonKey(fromJson: _readSearchSubscription) LocalSearchSubscriptionPreference searchSubscription
});


$LocalBookshelfPreferenceCopyWith<$Res> get bookshelf;$LocalWebtoonPreferenceCopyWith<$Res> get webtoon;$LocalPluginHomePreferenceCopyWith<$Res> get pluginHome;$LocalRealSrPreferenceCopyWith<$Res> get realSr;$LocalUpdatePreferenceCopyWith<$Res> get update;$LocalDesktopWindowPreferenceCopyWith<$Res> get desktopWindow;$LocalFontPreferenceCopyWith<$Res> get font;$LocalSyncPreferenceCopyWith<$Res> get sync;$LocalSearchSubscriptionPreferenceCopyWith<$Res> get searchSubscription;

}
/// @nodoc
class _$LocalPreferenceStateCopyWithImpl<$Res>
    implements $LocalPreferenceStateCopyWith<$Res> {
  _$LocalPreferenceStateCopyWithImpl(this._self, this._then);

  final LocalPreferenceState _self;
  final $Res Function(LocalPreferenceState) _then;

/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? bookshelf = null,Object? webtoon = null,Object? pluginHome = null,Object? realSr = null,Object? update = null,Object? desktopWindow = null,Object? font = null,Object? sync = null,Object? searchSubscription = null,}) {
  return _then(LocalPreferenceState(
bookshelf: null == bookshelf ? _self.bookshelf : bookshelf // ignore: cast_nullable_to_non_nullable
as LocalBookshelfPreference,webtoon: null == webtoon ? _self.webtoon : webtoon // ignore: cast_nullable_to_non_nullable
as LocalWebtoonPreference,pluginHome: null == pluginHome ? _self.pluginHome : pluginHome // ignore: cast_nullable_to_non_nullable
as LocalPluginHomePreference,realSr: null == realSr ? _self.realSr : realSr // ignore: cast_nullable_to_non_nullable
as LocalRealSrPreference,update: null == update ? _self.update : update // ignore: cast_nullable_to_non_nullable
as LocalUpdatePreference,desktopWindow: null == desktopWindow ? _self.desktopWindow : desktopWindow // ignore: cast_nullable_to_non_nullable
as LocalDesktopWindowPreference,font: null == font ? _self.font : font // ignore: cast_nullable_to_non_nullable
as LocalFontPreference,sync: null == sync ? _self.sync : sync // ignore: cast_nullable_to_non_nullable
as LocalSyncPreference,searchSubscription: null == searchSubscription ? _self.searchSubscription : searchSubscription // ignore: cast_nullable_to_non_nullable
as LocalSearchSubscriptionPreference,
  ));
}
/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalBookshelfPreferenceCopyWith<$Res> get bookshelf {
  
  return $LocalBookshelfPreferenceCopyWith<$Res>(_self.bookshelf, (value) {
    return _then(_self.copyWith(bookshelf: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalWebtoonPreferenceCopyWith<$Res> get webtoon {
  
  return $LocalWebtoonPreferenceCopyWith<$Res>(_self.webtoon, (value) {
    return _then(_self.copyWith(webtoon: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalPluginHomePreferenceCopyWith<$Res> get pluginHome {
  
  return $LocalPluginHomePreferenceCopyWith<$Res>(_self.pluginHome, (value) {
    return _then(_self.copyWith(pluginHome: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalRealSrPreferenceCopyWith<$Res> get realSr {
  
  return $LocalRealSrPreferenceCopyWith<$Res>(_self.realSr, (value) {
    return _then(_self.copyWith(realSr: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalUpdatePreferenceCopyWith<$Res> get update {
  
  return $LocalUpdatePreferenceCopyWith<$Res>(_self.update, (value) {
    return _then(_self.copyWith(update: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalDesktopWindowPreferenceCopyWith<$Res> get desktopWindow {
  
  return $LocalDesktopWindowPreferenceCopyWith<$Res>(_self.desktopWindow, (value) {
    return _then(_self.copyWith(desktopWindow: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalFontPreferenceCopyWith<$Res> get font {
  
  return $LocalFontPreferenceCopyWith<$Res>(_self.font, (value) {
    return _then(_self.copyWith(font: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalSyncPreferenceCopyWith<$Res> get sync {
  
  return $LocalSyncPreferenceCopyWith<$Res>(_self.sync, (value) {
    return _then(_self.copyWith(sync: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalSearchSubscriptionPreferenceCopyWith<$Res> get searchSubscription {
  
  return $LocalSearchSubscriptionPreferenceCopyWith<$Res>(_self.searchSubscription, (value) {
    return _then(_self.copyWith(searchSubscription: value));
  });
}
}


/// Adds pattern-matching-related methods to [LocalPreferenceState].
extension LocalPreferenceStatePatterns on LocalPreferenceState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalPreferenceState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalPreferenceState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalPreferenceState value)  $default,){
final _that = this;
switch (_that) {
case _LocalPreferenceState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalPreferenceState value)?  $default,){
final _that = this;
switch (_that) {
case _LocalPreferenceState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _readBookshelf)  LocalBookshelfPreference bookshelf, @JsonKey(fromJson: _readWebtoon)  LocalWebtoonPreference webtoon, @JsonKey(fromJson: _readPluginHome)  LocalPluginHomePreference pluginHome, @JsonKey(fromJson: _readRealSr)  LocalRealSrPreference realSr, @JsonKey(fromJson: _readUpdate)  LocalUpdatePreference update, @JsonKey(fromJson: _readDesktopWindow)  LocalDesktopWindowPreference desktopWindow, @JsonKey(fromJson: _readFont)  LocalFontPreference font, @JsonKey(fromJson: _readSync)  LocalSyncPreference sync, @JsonKey(fromJson: _readSearchSubscription)  LocalSearchSubscriptionPreference searchSubscription)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalPreferenceState() when $default != null:
return $default(_that.bookshelf,_that.webtoon,_that.pluginHome,_that.realSr,_that.update,_that.desktopWindow,_that.font,_that.sync,_that.searchSubscription);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _readBookshelf)  LocalBookshelfPreference bookshelf, @JsonKey(fromJson: _readWebtoon)  LocalWebtoonPreference webtoon, @JsonKey(fromJson: _readPluginHome)  LocalPluginHomePreference pluginHome, @JsonKey(fromJson: _readRealSr)  LocalRealSrPreference realSr, @JsonKey(fromJson: _readUpdate)  LocalUpdatePreference update, @JsonKey(fromJson: _readDesktopWindow)  LocalDesktopWindowPreference desktopWindow, @JsonKey(fromJson: _readFont)  LocalFontPreference font, @JsonKey(fromJson: _readSync)  LocalSyncPreference sync, @JsonKey(fromJson: _readSearchSubscription)  LocalSearchSubscriptionPreference searchSubscription)  $default,) {final _that = this;
switch (_that) {
case _LocalPreferenceState():
return $default(_that.bookshelf,_that.webtoon,_that.pluginHome,_that.realSr,_that.update,_that.desktopWindow,_that.font,_that.sync,_that.searchSubscription);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _readBookshelf)  LocalBookshelfPreference bookshelf, @JsonKey(fromJson: _readWebtoon)  LocalWebtoonPreference webtoon, @JsonKey(fromJson: _readPluginHome)  LocalPluginHomePreference pluginHome, @JsonKey(fromJson: _readRealSr)  LocalRealSrPreference realSr, @JsonKey(fromJson: _readUpdate)  LocalUpdatePreference update, @JsonKey(fromJson: _readDesktopWindow)  LocalDesktopWindowPreference desktopWindow, @JsonKey(fromJson: _readFont)  LocalFontPreference font, @JsonKey(fromJson: _readSync)  LocalSyncPreference sync, @JsonKey(fromJson: _readSearchSubscription)  LocalSearchSubscriptionPreference searchSubscription)?  $default,) {final _that = this;
switch (_that) {
case _LocalPreferenceState() when $default != null:
return $default(_that.bookshelf,_that.webtoon,_that.pluginHome,_that.realSr,_that.update,_that.desktopWindow,_that.font,_that.sync,_that.searchSubscription);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LocalPreferenceState with DiagnosticableTreeMixin implements LocalPreferenceState {
  const _LocalPreferenceState({@JsonKey(fromJson: _readBookshelf) this.bookshelf = const LocalBookshelfPreference(), @JsonKey(fromJson: _readWebtoon) this.webtoon = const LocalWebtoonPreference(), @JsonKey(fromJson: _readPluginHome) this.pluginHome = const LocalPluginHomePreference(), @JsonKey(fromJson: _readRealSr) this.realSr = const LocalRealSrPreference(), @JsonKey(fromJson: _readUpdate) this.update = const LocalUpdatePreference(), @JsonKey(fromJson: _readDesktopWindow) this.desktopWindow = const LocalDesktopWindowPreference(), @JsonKey(fromJson: _readFont) this.font = const LocalFontPreference(), @JsonKey(fromJson: _readSync) this.sync = const LocalSyncPreference(), @JsonKey(fromJson: _readSearchSubscription) this.searchSubscription = const LocalSearchSubscriptionPreference()});
  factory _LocalPreferenceState.fromJson(Map<String, dynamic> json) => _$LocalPreferenceStateFromJson(json);

@override@JsonKey(fromJson: _readBookshelf) final  LocalBookshelfPreference bookshelf;
@override@JsonKey(fromJson: _readWebtoon) final  LocalWebtoonPreference webtoon;
@override@JsonKey(fromJson: _readPluginHome) final  LocalPluginHomePreference pluginHome;
@override@JsonKey(fromJson: _readRealSr) final  LocalRealSrPreference realSr;
@override@JsonKey(fromJson: _readUpdate) final  LocalUpdatePreference update;
@override@JsonKey(fromJson: _readDesktopWindow) final  LocalDesktopWindowPreference desktopWindow;
@override@JsonKey(fromJson: _readFont) final  LocalFontPreference font;
@override@JsonKey(fromJson: _readSync) final  LocalSyncPreference sync;
@override@JsonKey(fromJson: _readSearchSubscription) final  LocalSearchSubscriptionPreference searchSubscription;

/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalPreferenceStateCopyWith<_LocalPreferenceState> get copyWith => __$LocalPreferenceStateCopyWithImpl<_LocalPreferenceState>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LocalPreferenceStateToJson(this, );
}
@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'LocalPreferenceState'))
    ..add(DiagnosticsProperty('bookshelf', bookshelf))..add(DiagnosticsProperty('webtoon', webtoon))..add(DiagnosticsProperty('pluginHome', pluginHome))..add(DiagnosticsProperty('realSr', realSr))..add(DiagnosticsProperty('update', update))..add(DiagnosticsProperty('desktopWindow', desktopWindow))..add(DiagnosticsProperty('font', font))..add(DiagnosticsProperty('sync', sync))..add(DiagnosticsProperty('searchSubscription', searchSubscription));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalPreferenceState&&(identical(other.bookshelf, bookshelf) || other.bookshelf == bookshelf)&&(identical(other.webtoon, webtoon) || other.webtoon == webtoon)&&(identical(other.pluginHome, pluginHome) || other.pluginHome == pluginHome)&&(identical(other.realSr, realSr) || other.realSr == realSr)&&(identical(other.update, update) || other.update == update)&&(identical(other.desktopWindow, desktopWindow) || other.desktopWindow == desktopWindow)&&(identical(other.font, font) || other.font == font)&&(identical(other.sync, sync) || other.sync == sync)&&(identical(other.searchSubscription, searchSubscription) || other.searchSubscription == searchSubscription));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,bookshelf,webtoon,pluginHome,realSr,update,desktopWindow,font,sync,searchSubscription);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'LocalPreferenceState(bookshelf: $bookshelf, webtoon: $webtoon, pluginHome: $pluginHome, realSr: $realSr, update: $update, desktopWindow: $desktopWindow, font: $font, sync: $sync, searchSubscription: $searchSubscription)';
}


}

/// @nodoc
abstract mixin class _$LocalPreferenceStateCopyWith<$Res> implements $LocalPreferenceStateCopyWith<$Res> {
  factory _$LocalPreferenceStateCopyWith(_LocalPreferenceState value, $Res Function(_LocalPreferenceState) _then) = __$LocalPreferenceStateCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _readBookshelf) LocalBookshelfPreference bookshelf,@JsonKey(fromJson: _readWebtoon) LocalWebtoonPreference webtoon,@JsonKey(fromJson: _readPluginHome) LocalPluginHomePreference pluginHome,@JsonKey(fromJson: _readRealSr) LocalRealSrPreference realSr,@JsonKey(fromJson: _readUpdate) LocalUpdatePreference update,@JsonKey(fromJson: _readDesktopWindow) LocalDesktopWindowPreference desktopWindow,@JsonKey(fromJson: _readFont) LocalFontPreference font,@JsonKey(fromJson: _readSync) LocalSyncPreference sync,@JsonKey(fromJson: _readSearchSubscription) LocalSearchSubscriptionPreference searchSubscription
});


@override $LocalBookshelfPreferenceCopyWith<$Res> get bookshelf;@override $LocalWebtoonPreferenceCopyWith<$Res> get webtoon;@override $LocalPluginHomePreferenceCopyWith<$Res> get pluginHome;@override $LocalRealSrPreferenceCopyWith<$Res> get realSr;@override $LocalUpdatePreferenceCopyWith<$Res> get update;@override $LocalDesktopWindowPreferenceCopyWith<$Res> get desktopWindow;@override $LocalFontPreferenceCopyWith<$Res> get font;@override $LocalSyncPreferenceCopyWith<$Res> get sync;@override $LocalSearchSubscriptionPreferenceCopyWith<$Res> get searchSubscription;

}
/// @nodoc
class __$LocalPreferenceStateCopyWithImpl<$Res>
    implements _$LocalPreferenceStateCopyWith<$Res> {
  __$LocalPreferenceStateCopyWithImpl(this._self, this._then);

  final _LocalPreferenceState _self;
  final $Res Function(_LocalPreferenceState) _then;

/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? bookshelf = null,Object? webtoon = null,Object? pluginHome = null,Object? realSr = null,Object? update = null,Object? desktopWindow = null,Object? font = null,Object? sync = null,Object? searchSubscription = null,}) {
  return _then(_LocalPreferenceState(
bookshelf: null == bookshelf ? _self.bookshelf : bookshelf // ignore: cast_nullable_to_non_nullable
as LocalBookshelfPreference,webtoon: null == webtoon ? _self.webtoon : webtoon // ignore: cast_nullable_to_non_nullable
as LocalWebtoonPreference,pluginHome: null == pluginHome ? _self.pluginHome : pluginHome // ignore: cast_nullable_to_non_nullable
as LocalPluginHomePreference,realSr: null == realSr ? _self.realSr : realSr // ignore: cast_nullable_to_non_nullable
as LocalRealSrPreference,update: null == update ? _self.update : update // ignore: cast_nullable_to_non_nullable
as LocalUpdatePreference,desktopWindow: null == desktopWindow ? _self.desktopWindow : desktopWindow // ignore: cast_nullable_to_non_nullable
as LocalDesktopWindowPreference,font: null == font ? _self.font : font // ignore: cast_nullable_to_non_nullable
as LocalFontPreference,sync: null == sync ? _self.sync : sync // ignore: cast_nullable_to_non_nullable
as LocalSyncPreference,searchSubscription: null == searchSubscription ? _self.searchSubscription : searchSubscription // ignore: cast_nullable_to_non_nullable
as LocalSearchSubscriptionPreference,
  ));
}

/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalBookshelfPreferenceCopyWith<$Res> get bookshelf {
  
  return $LocalBookshelfPreferenceCopyWith<$Res>(_self.bookshelf, (value) {
    return _then(_self.copyWith(bookshelf: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalWebtoonPreferenceCopyWith<$Res> get webtoon {
  
  return $LocalWebtoonPreferenceCopyWith<$Res>(_self.webtoon, (value) {
    return _then(_self.copyWith(webtoon: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalPluginHomePreferenceCopyWith<$Res> get pluginHome {
  
  return $LocalPluginHomePreferenceCopyWith<$Res>(_self.pluginHome, (value) {
    return _then(_self.copyWith(pluginHome: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalRealSrPreferenceCopyWith<$Res> get realSr {
  
  return $LocalRealSrPreferenceCopyWith<$Res>(_self.realSr, (value) {
    return _then(_self.copyWith(realSr: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalUpdatePreferenceCopyWith<$Res> get update {
  
  return $LocalUpdatePreferenceCopyWith<$Res>(_self.update, (value) {
    return _then(_self.copyWith(update: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalDesktopWindowPreferenceCopyWith<$Res> get desktopWindow {
  
  return $LocalDesktopWindowPreferenceCopyWith<$Res>(_self.desktopWindow, (value) {
    return _then(_self.copyWith(desktopWindow: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalFontPreferenceCopyWith<$Res> get font {
  
  return $LocalFontPreferenceCopyWith<$Res>(_self.font, (value) {
    return _then(_self.copyWith(font: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalSyncPreferenceCopyWith<$Res> get sync {
  
  return $LocalSyncPreferenceCopyWith<$Res>(_self.sync, (value) {
    return _then(_self.copyWith(sync: value));
  });
}/// Create a copy of LocalPreferenceState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocalSearchSubscriptionPreferenceCopyWith<$Res> get searchSubscription {
  
  return $LocalSearchSubscriptionPreferenceCopyWith<$Res>(_self.searchSubscription, (value) {
    return _then(_self.copyWith(searchSubscription: value));
  });
}
}

// dart format on
