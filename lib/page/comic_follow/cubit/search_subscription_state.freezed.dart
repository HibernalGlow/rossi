// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'search_subscription_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$SearchSubscriptionState {

 SearchSubscriptionStatus get status; List<SearchSubscription> get items; bool get isCheckingUpdates; String get result; int get revision; SearchSubscriptionFilter get filter; SearchSubscriptionSort get sort;
/// Create a copy of SearchSubscriptionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SearchSubscriptionStateCopyWith<SearchSubscriptionState> get copyWith => _$SearchSubscriptionStateCopyWithImpl<SearchSubscriptionState>(this as SearchSubscriptionState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as SearchSubscriptionState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SearchSubscriptionState&&(identical(other.status, _this.status) || other.status == _this.status)&&const DeepCollectionEquality().equals(other.items, _this.items)&&(identical(other.isCheckingUpdates, _this.isCheckingUpdates) || other.isCheckingUpdates == _this.isCheckingUpdates)&&(identical(other.result, _this.result) || other.result == _this.result)&&(identical(other.revision, _this.revision) || other.revision == _this.revision)&&(identical(other.filter, _this.filter) || other.filter == _this.filter)&&(identical(other.sort, _this.sort) || other.sort == _this.sort));
}


@override
int get hashCode {
  final _this = this as SearchSubscriptionState;
  return Object.hash(runtimeType,_this.status,const DeepCollectionEquality().hash(_this.items),_this.isCheckingUpdates,_this.result,_this.revision,_this.filter,_this.sort);
}

@override
String toString() {
  final _this = this as SearchSubscriptionState;
  return 'SearchSubscriptionState(status: ${_this.status}, items: ${_this.items}, isCheckingUpdates: ${_this.isCheckingUpdates}, result: ${_this.result}, revision: ${_this.revision}, filter: ${_this.filter}, sort: ${_this.sort})';
}


}

/// @nodoc
abstract mixin class $SearchSubscriptionStateCopyWith<$Res>  {
  factory $SearchSubscriptionStateCopyWith(SearchSubscriptionState value, $Res Function(SearchSubscriptionState) _then) = _$SearchSubscriptionStateCopyWithImpl;
@useResult
$Res call({
 SearchSubscriptionStatus status, List<SearchSubscription> items, bool isCheckingUpdates, String result, int revision, SearchSubscriptionFilter filter, SearchSubscriptionSort sort
});




}
/// @nodoc
class _$SearchSubscriptionStateCopyWithImpl<$Res>
    implements $SearchSubscriptionStateCopyWith<$Res> {
  _$SearchSubscriptionStateCopyWithImpl(this._self, this._then);

  final SearchSubscriptionState _self;
  final $Res Function(SearchSubscriptionState) _then;

/// Create a copy of SearchSubscriptionState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? status = null,Object? items = null,Object? isCheckingUpdates = null,Object? result = null,Object? revision = null,Object? filter = null,Object? sort = null,}) {
  return _then(SearchSubscriptionState(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as SearchSubscriptionStatus,items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<SearchSubscription>,isCheckingUpdates: null == isCheckingUpdates ? _self.isCheckingUpdates : isCheckingUpdates // ignore: cast_nullable_to_non_nullable
as bool,result: null == result ? _self.result : result // ignore: cast_nullable_to_non_nullable
as String,revision: null == revision ? _self.revision : revision // ignore: cast_nullable_to_non_nullable
as int,filter: null == filter ? _self.filter : filter // ignore: cast_nullable_to_non_nullable
as SearchSubscriptionFilter,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as SearchSubscriptionSort,
  ));
}

}


/// Adds pattern-matching-related methods to [SearchSubscriptionState].
extension SearchSubscriptionStatePatterns on SearchSubscriptionState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SearchSubscriptionState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SearchSubscriptionState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SearchSubscriptionState value)  $default,){
final _that = this;
switch (_that) {
case _SearchSubscriptionState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SearchSubscriptionState value)?  $default,){
final _that = this;
switch (_that) {
case _SearchSubscriptionState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( SearchSubscriptionStatus status,  List<SearchSubscription> items,  bool isCheckingUpdates,  String result,  int revision,  SearchSubscriptionFilter filter,  SearchSubscriptionSort sort)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SearchSubscriptionState() when $default != null:
return $default(_that.status,_that.items,_that.isCheckingUpdates,_that.result,_that.revision,_that.filter,_that.sort);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( SearchSubscriptionStatus status,  List<SearchSubscription> items,  bool isCheckingUpdates,  String result,  int revision,  SearchSubscriptionFilter filter,  SearchSubscriptionSort sort)  $default,) {final _that = this;
switch (_that) {
case _SearchSubscriptionState():
return $default(_that.status,_that.items,_that.isCheckingUpdates,_that.result,_that.revision,_that.filter,_that.sort);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( SearchSubscriptionStatus status,  List<SearchSubscription> items,  bool isCheckingUpdates,  String result,  int revision,  SearchSubscriptionFilter filter,  SearchSubscriptionSort sort)?  $default,) {final _that = this;
switch (_that) {
case _SearchSubscriptionState() when $default != null:
return $default(_that.status,_that.items,_that.isCheckingUpdates,_that.result,_that.revision,_that.filter,_that.sort);case _:
  return null;

}
}

}

/// @nodoc


class _SearchSubscriptionState extends SearchSubscriptionState {
  const _SearchSubscriptionState({this.status = SearchSubscriptionStatus.initial,  List<SearchSubscription> items = const <SearchSubscription>[], this.isCheckingUpdates = false, this.result = '', this.revision = 0, this.filter = SearchSubscriptionFilter.all, this.sort = SearchSubscriptionSort.recentCheck}): _items = items,super._();
  

@override@JsonKey() final  SearchSubscriptionStatus status;
 final  List<SearchSubscription> _items;
@override@JsonKey() List<SearchSubscription> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@override@JsonKey() final  bool isCheckingUpdates;
@override@JsonKey() final  String result;
@override@JsonKey() final  int revision;
@override@JsonKey() final  SearchSubscriptionFilter filter;
@override@JsonKey() final  SearchSubscriptionSort sort;

/// Create a copy of SearchSubscriptionState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SearchSubscriptionStateCopyWith<_SearchSubscriptionState> get copyWith => __$SearchSubscriptionStateCopyWithImpl<_SearchSubscriptionState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SearchSubscriptionState&&(identical(other.status, status) || other.status == status)&&const DeepCollectionEquality().equals(other.items, _items)&&(identical(other.isCheckingUpdates, isCheckingUpdates) || other.isCheckingUpdates == isCheckingUpdates)&&(identical(other.result, result) || other.result == result)&&(identical(other.revision, revision) || other.revision == revision)&&(identical(other.filter, filter) || other.filter == filter)&&(identical(other.sort, sort) || other.sort == sort));
}


@override
int get hashCode {
    return Object.hash(runtimeType,status,const DeepCollectionEquality().hash(_items),isCheckingUpdates,result,revision,filter,sort);
}

@override
String toString() {
    return 'SearchSubscriptionState(status: $status, items: $items, isCheckingUpdates: $isCheckingUpdates, result: $result, revision: $revision, filter: $filter, sort: $sort)';
}


}

/// @nodoc
abstract mixin class _$SearchSubscriptionStateCopyWith<$Res> implements $SearchSubscriptionStateCopyWith<$Res> {
  factory _$SearchSubscriptionStateCopyWith(_SearchSubscriptionState value, $Res Function(_SearchSubscriptionState) _then) = __$SearchSubscriptionStateCopyWithImpl;
@override @useResult
$Res call({
 SearchSubscriptionStatus status, List<SearchSubscription> items, bool isCheckingUpdates, String result, int revision, SearchSubscriptionFilter filter, SearchSubscriptionSort sort
});




}
/// @nodoc
class __$SearchSubscriptionStateCopyWithImpl<$Res>
    implements _$SearchSubscriptionStateCopyWith<$Res> {
  __$SearchSubscriptionStateCopyWithImpl(this._self, this._then);

  final _SearchSubscriptionState _self;
  final $Res Function(_SearchSubscriptionState) _then;

/// Create a copy of SearchSubscriptionState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? status = null,Object? items = null,Object? isCheckingUpdates = null,Object? result = null,Object? revision = null,Object? filter = null,Object? sort = null,}) {
  return _then(_SearchSubscriptionState(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as SearchSubscriptionStatus,items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<SearchSubscription>,isCheckingUpdates: null == isCheckingUpdates ? _self.isCheckingUpdates : isCheckingUpdates // ignore: cast_nullable_to_non_nullable
as bool,result: null == result ? _self.result : result // ignore: cast_nullable_to_non_nullable
as String,revision: null == revision ? _self.revision : revision // ignore: cast_nullable_to_non_nullable
as int,filter: null == filter ? _self.filter : filter // ignore: cast_nullable_to_non_nullable
as SearchSubscriptionFilter,sort: null == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as SearchSubscriptionSort,
  ));
}


}

// dart format on
