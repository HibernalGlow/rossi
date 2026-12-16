// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'folder_shelf_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$FolderShelfState {

 ShelfPageMode get mode; String get currentPath;/// 隐藏文件夹（平铺模式）：不展示文件夹层级，漫画跨文件夹混排。
 bool get hideFolders;/// 隐藏文件夹及其内部漫画：仅展示根目录漫画。
 bool get hideFolderComics; List<ComicFolder> get folders; Map<String, int> get folderComicCounts; Map<String, ComicSimplifyEntryInfo> get folderCovers; List<ComicSimplifyEntryInfo> get comics; Map<String, String> get comicSearchTexts; Set<String> get unreadComicKeys; SearchStatusState? get search; bool get isLoading; bool get isLoadingMore;/// 下一页的原始行偏移（链接/历史）。
 int get nextOffset;/// 是否还有更多页。
 bool get hasMore; String? get error; bool get sortAscending; bool get selectionMode; Set<String> get selectedFolderPaths; Set<String> get selectedComicKeys;
/// Create a copy of FolderShelfState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FolderShelfStateCopyWith<FolderShelfState> get copyWith => _$FolderShelfStateCopyWithImpl<FolderShelfState>(this as FolderShelfState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as FolderShelfState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FolderShelfState&&(identical(other.mode, _this.mode) || other.mode == _this.mode)&&(identical(other.currentPath, _this.currentPath) || other.currentPath == _this.currentPath)&&(identical(other.hideFolders, _this.hideFolders) || other.hideFolders == _this.hideFolders)&&(identical(other.hideFolderComics, _this.hideFolderComics) || other.hideFolderComics == _this.hideFolderComics)&&const DeepCollectionEquality().equals(other.folders, _this.folders)&&const DeepCollectionEquality().equals(other.folderComicCounts, _this.folderComicCounts)&&const DeepCollectionEquality().equals(other.folderCovers, _this.folderCovers)&&const DeepCollectionEquality().equals(other.comics, _this.comics)&&const DeepCollectionEquality().equals(other.comicSearchTexts, _this.comicSearchTexts)&&const DeepCollectionEquality().equals(other.unreadComicKeys, _this.unreadComicKeys)&&(identical(other.search, _this.search) || other.search == _this.search)&&(identical(other.isLoading, _this.isLoading) || other.isLoading == _this.isLoading)&&(identical(other.isLoadingMore, _this.isLoadingMore) || other.isLoadingMore == _this.isLoadingMore)&&(identical(other.nextOffset, _this.nextOffset) || other.nextOffset == _this.nextOffset)&&(identical(other.hasMore, _this.hasMore) || other.hasMore == _this.hasMore)&&(identical(other.error, _this.error) || other.error == _this.error)&&(identical(other.sortAscending, _this.sortAscending) || other.sortAscending == _this.sortAscending)&&(identical(other.selectionMode, _this.selectionMode) || other.selectionMode == _this.selectionMode)&&const DeepCollectionEquality().equals(other.selectedFolderPaths, _this.selectedFolderPaths)&&const DeepCollectionEquality().equals(other.selectedComicKeys, _this.selectedComicKeys));
}


@override
int get hashCode {
  final _this = this as FolderShelfState;
  return Object.hashAll([runtimeType,_this.mode,_this.currentPath,_this.hideFolders,_this.hideFolderComics,const DeepCollectionEquality().hash(_this.folders),const DeepCollectionEquality().hash(_this.folderComicCounts),const DeepCollectionEquality().hash(_this.folderCovers),const DeepCollectionEquality().hash(_this.comics),const DeepCollectionEquality().hash(_this.comicSearchTexts),const DeepCollectionEquality().hash(_this.unreadComicKeys),_this.search,_this.isLoading,_this.isLoadingMore,_this.nextOffset,_this.hasMore,_this.error,_this.sortAscending,_this.selectionMode,const DeepCollectionEquality().hash(_this.selectedFolderPaths),const DeepCollectionEquality().hash(_this.selectedComicKeys)]);
}

@override
String toString() {
  final _this = this as FolderShelfState;
  return 'FolderShelfState(mode: ${_this.mode}, currentPath: ${_this.currentPath}, hideFolders: ${_this.hideFolders}, hideFolderComics: ${_this.hideFolderComics}, folders: ${_this.folders}, folderComicCounts: ${_this.folderComicCounts}, folderCovers: ${_this.folderCovers}, comics: ${_this.comics}, comicSearchTexts: ${_this.comicSearchTexts}, unreadComicKeys: ${_this.unreadComicKeys}, search: ${_this.search}, isLoading: ${_this.isLoading}, isLoadingMore: ${_this.isLoadingMore}, nextOffset: ${_this.nextOffset}, hasMore: ${_this.hasMore}, error: ${_this.error}, sortAscending: ${_this.sortAscending}, selectionMode: ${_this.selectionMode}, selectedFolderPaths: ${_this.selectedFolderPaths}, selectedComicKeys: ${_this.selectedComicKeys})';
}


}

/// @nodoc
abstract mixin class $FolderShelfStateCopyWith<$Res>  {
  factory $FolderShelfStateCopyWith(FolderShelfState value, $Res Function(FolderShelfState) _then) = _$FolderShelfStateCopyWithImpl;
@useResult
$Res call({
 ShelfPageMode mode, String currentPath, bool hideFolders, bool hideFolderComics, List<ComicFolder> folders, Map<String, int> folderComicCounts, Map<String, ComicSimplifyEntryInfo> folderCovers, List<ComicSimplifyEntryInfo> comics, Map<String, String> comicSearchTexts, Set<String> unreadComicKeys, SearchStatusState? search, bool isLoading, bool isLoadingMore, int nextOffset, bool hasMore, String? error, bool sortAscending, bool selectionMode, Set<String> selectedFolderPaths, Set<String> selectedComicKeys
});


$SearchStatusStateCopyWith<$Res>? get search;

}
/// @nodoc
class _$FolderShelfStateCopyWithImpl<$Res>
    implements $FolderShelfStateCopyWith<$Res> {
  _$FolderShelfStateCopyWithImpl(this._self, this._then);

  final FolderShelfState _self;
  final $Res Function(FolderShelfState) _then;

/// Create a copy of FolderShelfState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? mode = null,Object? currentPath = null,Object? hideFolders = null,Object? hideFolderComics = null,Object? folders = null,Object? folderComicCounts = null,Object? folderCovers = null,Object? comics = null,Object? comicSearchTexts = null,Object? unreadComicKeys = null,Object? search = freezed,Object? isLoading = null,Object? isLoadingMore = null,Object? nextOffset = null,Object? hasMore = null,Object? error = freezed,Object? sortAscending = null,Object? selectionMode = null,Object? selectedFolderPaths = null,Object? selectedComicKeys = null,}) {
  return _then(FolderShelfState(
mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ShelfPageMode,currentPath: null == currentPath ? _self.currentPath : currentPath // ignore: cast_nullable_to_non_nullable
as String,hideFolders: null == hideFolders ? _self.hideFolders : hideFolders // ignore: cast_nullable_to_non_nullable
as bool,hideFolderComics: null == hideFolderComics ? _self.hideFolderComics : hideFolderComics // ignore: cast_nullable_to_non_nullable
as bool,folders: null == folders ? _self.folders : folders // ignore: cast_nullable_to_non_nullable
as List<ComicFolder>,folderComicCounts: null == folderComicCounts ? _self.folderComicCounts : folderComicCounts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,folderCovers: null == folderCovers ? _self.folderCovers : folderCovers // ignore: cast_nullable_to_non_nullable
as Map<String, ComicSimplifyEntryInfo>,comics: null == comics ? _self.comics : comics // ignore: cast_nullable_to_non_nullable
as List<ComicSimplifyEntryInfo>,comicSearchTexts: null == comicSearchTexts ? _self.comicSearchTexts : comicSearchTexts // ignore: cast_nullable_to_non_nullable
as Map<String, String>,unreadComicKeys: null == unreadComicKeys ? _self.unreadComicKeys : unreadComicKeys // ignore: cast_nullable_to_non_nullable
as Set<String>,search: freezed == search ? _self.search : search // ignore: cast_nullable_to_non_nullable
as SearchStatusState?,isLoading: null == isLoading ? _self.isLoading : isLoading // ignore: cast_nullable_to_non_nullable
as bool,isLoadingMore: null == isLoadingMore ? _self.isLoadingMore : isLoadingMore // ignore: cast_nullable_to_non_nullable
as bool,nextOffset: null == nextOffset ? _self.nextOffset : nextOffset // ignore: cast_nullable_to_non_nullable
as int,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,sortAscending: null == sortAscending ? _self.sortAscending : sortAscending // ignore: cast_nullable_to_non_nullable
as bool,selectionMode: null == selectionMode ? _self.selectionMode : selectionMode // ignore: cast_nullable_to_non_nullable
as bool,selectedFolderPaths: null == selectedFolderPaths ? _self.selectedFolderPaths : selectedFolderPaths // ignore: cast_nullable_to_non_nullable
as Set<String>,selectedComicKeys: null == selectedComicKeys ? _self.selectedComicKeys : selectedComicKeys // ignore: cast_nullable_to_non_nullable
as Set<String>,
  ));
}
/// Create a copy of FolderShelfState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SearchStatusStateCopyWith<$Res>? get search {
    if (_self.search == null) {
    return null;
  }

  return $SearchStatusStateCopyWith<$Res>(_self.search!, (value) {
    return _then(_self.copyWith(search: value));
  });
}
}


/// Adds pattern-matching-related methods to [FolderShelfState].
extension FolderShelfStatePatterns on FolderShelfState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FolderShelfState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FolderShelfState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FolderShelfState value)  $default,){
final _that = this;
switch (_that) {
case _FolderShelfState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FolderShelfState value)?  $default,){
final _that = this;
switch (_that) {
case _FolderShelfState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ShelfPageMode mode,  String currentPath,  bool hideFolders,  bool hideFolderComics,  List<ComicFolder> folders,  Map<String, int> folderComicCounts,  Map<String, ComicSimplifyEntryInfo> folderCovers,  List<ComicSimplifyEntryInfo> comics,  Map<String, String> comicSearchTexts,  Set<String> unreadComicKeys,  SearchStatusState? search,  bool isLoading,  bool isLoadingMore,  int nextOffset,  bool hasMore,  String? error,  bool sortAscending,  bool selectionMode,  Set<String> selectedFolderPaths,  Set<String> selectedComicKeys)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FolderShelfState() when $default != null:
return $default(_that.mode,_that.currentPath,_that.hideFolders,_that.hideFolderComics,_that.folders,_that.folderComicCounts,_that.folderCovers,_that.comics,_that.comicSearchTexts,_that.unreadComicKeys,_that.search,_that.isLoading,_that.isLoadingMore,_that.nextOffset,_that.hasMore,_that.error,_that.sortAscending,_that.selectionMode,_that.selectedFolderPaths,_that.selectedComicKeys);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ShelfPageMode mode,  String currentPath,  bool hideFolders,  bool hideFolderComics,  List<ComicFolder> folders,  Map<String, int> folderComicCounts,  Map<String, ComicSimplifyEntryInfo> folderCovers,  List<ComicSimplifyEntryInfo> comics,  Map<String, String> comicSearchTexts,  Set<String> unreadComicKeys,  SearchStatusState? search,  bool isLoading,  bool isLoadingMore,  int nextOffset,  bool hasMore,  String? error,  bool sortAscending,  bool selectionMode,  Set<String> selectedFolderPaths,  Set<String> selectedComicKeys)  $default,) {final _that = this;
switch (_that) {
case _FolderShelfState():
return $default(_that.mode,_that.currentPath,_that.hideFolders,_that.hideFolderComics,_that.folders,_that.folderComicCounts,_that.folderCovers,_that.comics,_that.comicSearchTexts,_that.unreadComicKeys,_that.search,_that.isLoading,_that.isLoadingMore,_that.nextOffset,_that.hasMore,_that.error,_that.sortAscending,_that.selectionMode,_that.selectedFolderPaths,_that.selectedComicKeys);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ShelfPageMode mode,  String currentPath,  bool hideFolders,  bool hideFolderComics,  List<ComicFolder> folders,  Map<String, int> folderComicCounts,  Map<String, ComicSimplifyEntryInfo> folderCovers,  List<ComicSimplifyEntryInfo> comics,  Map<String, String> comicSearchTexts,  Set<String> unreadComicKeys,  SearchStatusState? search,  bool isLoading,  bool isLoadingMore,  int nextOffset,  bool hasMore,  String? error,  bool sortAscending,  bool selectionMode,  Set<String> selectedFolderPaths,  Set<String> selectedComicKeys)?  $default,) {final _that = this;
switch (_that) {
case _FolderShelfState() when $default != null:
return $default(_that.mode,_that.currentPath,_that.hideFolders,_that.hideFolderComics,_that.folders,_that.folderComicCounts,_that.folderCovers,_that.comics,_that.comicSearchTexts,_that.unreadComicKeys,_that.search,_that.isLoading,_that.isLoadingMore,_that.nextOffset,_that.hasMore,_that.error,_that.sortAscending,_that.selectionMode,_that.selectedFolderPaths,_that.selectedComicKeys);case _:
  return null;

}
}

}

/// @nodoc


class _FolderShelfState extends FolderShelfState {
  const _FolderShelfState({required this.mode, this.currentPath = kFolderShelfRootPath, this.hideFolders = false, this.hideFolderComics = false,  List<ComicFolder> folders = const <ComicFolder>[],  Map<String, int> folderComicCounts = const <String, int>{},  Map<String, ComicSimplifyEntryInfo> folderCovers = const <String, ComicSimplifyEntryInfo>{},  List<ComicSimplifyEntryInfo> comics = const <ComicSimplifyEntryInfo>[],  Map<String, String> comicSearchTexts = const <String, String>{},  Set<String> unreadComicKeys = const <String>{}, this.search, this.isLoading = false, this.isLoadingMore = false, this.nextOffset = 0, this.hasMore = false, this.error, this.sortAscending = false, this.selectionMode = false,  Set<String> selectedFolderPaths = const <String>{},  Set<String> selectedComicKeys = const <String>{}}): _folders = folders,_folderComicCounts = folderComicCounts,_folderCovers = folderCovers,_comics = comics,_comicSearchTexts = comicSearchTexts,_unreadComicKeys = unreadComicKeys,_selectedFolderPaths = selectedFolderPaths,_selectedComicKeys = selectedComicKeys,super._();
  

@override final  ShelfPageMode mode;
@override@JsonKey() final  String currentPath;
/// 隐藏文件夹（平铺模式）：不展示文件夹层级，漫画跨文件夹混排。
@override@JsonKey() final  bool hideFolders;
/// 隐藏文件夹及其内部漫画：仅展示根目录漫画。
@override@JsonKey() final  bool hideFolderComics;
 final  List<ComicFolder> _folders;
@override@JsonKey() List<ComicFolder> get folders {
  if (_folders is EqualUnmodifiableListView) return _folders;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_folders);
}

 final  Map<String, int> _folderComicCounts;
@override@JsonKey() Map<String, int> get folderComicCounts {
  if (_folderComicCounts is EqualUnmodifiableMapView) return _folderComicCounts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_folderComicCounts);
}

 final  Map<String, ComicSimplifyEntryInfo> _folderCovers;
@override@JsonKey() Map<String, ComicSimplifyEntryInfo> get folderCovers {
  if (_folderCovers is EqualUnmodifiableMapView) return _folderCovers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_folderCovers);
}

 final  List<ComicSimplifyEntryInfo> _comics;
@override@JsonKey() List<ComicSimplifyEntryInfo> get comics {
  if (_comics is EqualUnmodifiableListView) return _comics;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_comics);
}

 final  Map<String, String> _comicSearchTexts;
@override@JsonKey() Map<String, String> get comicSearchTexts {
  if (_comicSearchTexts is EqualUnmodifiableMapView) return _comicSearchTexts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_comicSearchTexts);
}

 final  Set<String> _unreadComicKeys;
@override@JsonKey() Set<String> get unreadComicKeys {
  if (_unreadComicKeys is EqualUnmodifiableSetView) return _unreadComicKeys;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_unreadComicKeys);
}

@override final  SearchStatusState? search;
@override@JsonKey() final  bool isLoading;
@override@JsonKey() final  bool isLoadingMore;
/// 下一页的原始行偏移（链接/历史）。
@override@JsonKey() final  int nextOffset;
/// 是否还有更多页。
@override@JsonKey() final  bool hasMore;
@override final  String? error;
@override@JsonKey() final  bool sortAscending;
@override@JsonKey() final  bool selectionMode;
 final  Set<String> _selectedFolderPaths;
@override@JsonKey() Set<String> get selectedFolderPaths {
  if (_selectedFolderPaths is EqualUnmodifiableSetView) return _selectedFolderPaths;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_selectedFolderPaths);
}

 final  Set<String> _selectedComicKeys;
@override@JsonKey() Set<String> get selectedComicKeys {
  if (_selectedComicKeys is EqualUnmodifiableSetView) return _selectedComicKeys;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_selectedComicKeys);
}


/// Create a copy of FolderShelfState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FolderShelfStateCopyWith<_FolderShelfState> get copyWith => __$FolderShelfStateCopyWithImpl<_FolderShelfState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _FolderShelfState&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.currentPath, currentPath) || other.currentPath == currentPath)&&(identical(other.hideFolders, hideFolders) || other.hideFolders == hideFolders)&&(identical(other.hideFolderComics, hideFolderComics) || other.hideFolderComics == hideFolderComics)&&const DeepCollectionEquality().equals(other.folders, _folders)&&const DeepCollectionEquality().equals(other.folderComicCounts, _folderComicCounts)&&const DeepCollectionEquality().equals(other.folderCovers, _folderCovers)&&const DeepCollectionEquality().equals(other.comics, _comics)&&const DeepCollectionEquality().equals(other.comicSearchTexts, _comicSearchTexts)&&const DeepCollectionEquality().equals(other.unreadComicKeys, _unreadComicKeys)&&(identical(other.search, search) || other.search == search)&&(identical(other.isLoading, isLoading) || other.isLoading == isLoading)&&(identical(other.isLoadingMore, isLoadingMore) || other.isLoadingMore == isLoadingMore)&&(identical(other.nextOffset, nextOffset) || other.nextOffset == nextOffset)&&(identical(other.hasMore, hasMore) || other.hasMore == hasMore)&&(identical(other.error, error) || other.error == error)&&(identical(other.sortAscending, sortAscending) || other.sortAscending == sortAscending)&&(identical(other.selectionMode, selectionMode) || other.selectionMode == selectionMode)&&const DeepCollectionEquality().equals(other.selectedFolderPaths, _selectedFolderPaths)&&const DeepCollectionEquality().equals(other.selectedComicKeys, _selectedComicKeys));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,mode,currentPath,hideFolders,hideFolderComics,const DeepCollectionEquality().hash(_folders),const DeepCollectionEquality().hash(_folderComicCounts),const DeepCollectionEquality().hash(_folderCovers),const DeepCollectionEquality().hash(_comics),const DeepCollectionEquality().hash(_comicSearchTexts),const DeepCollectionEquality().hash(_unreadComicKeys),search,isLoading,isLoadingMore,nextOffset,hasMore,error,sortAscending,selectionMode,const DeepCollectionEquality().hash(_selectedFolderPaths),const DeepCollectionEquality().hash(_selectedComicKeys)]);
}

@override
String toString() {
    return 'FolderShelfState(mode: $mode, currentPath: $currentPath, hideFolders: $hideFolders, hideFolderComics: $hideFolderComics, folders: $folders, folderComicCounts: $folderComicCounts, folderCovers: $folderCovers, comics: $comics, comicSearchTexts: $comicSearchTexts, unreadComicKeys: $unreadComicKeys, search: $search, isLoading: $isLoading, isLoadingMore: $isLoadingMore, nextOffset: $nextOffset, hasMore: $hasMore, error: $error, sortAscending: $sortAscending, selectionMode: $selectionMode, selectedFolderPaths: $selectedFolderPaths, selectedComicKeys: $selectedComicKeys)';
}


}

/// @nodoc
abstract mixin class _$FolderShelfStateCopyWith<$Res> implements $FolderShelfStateCopyWith<$Res> {
  factory _$FolderShelfStateCopyWith(_FolderShelfState value, $Res Function(_FolderShelfState) _then) = __$FolderShelfStateCopyWithImpl;
@override @useResult
$Res call({
 ShelfPageMode mode, String currentPath, bool hideFolders, bool hideFolderComics, List<ComicFolder> folders, Map<String, int> folderComicCounts, Map<String, ComicSimplifyEntryInfo> folderCovers, List<ComicSimplifyEntryInfo> comics, Map<String, String> comicSearchTexts, Set<String> unreadComicKeys, SearchStatusState? search, bool isLoading, bool isLoadingMore, int nextOffset, bool hasMore, String? error, bool sortAscending, bool selectionMode, Set<String> selectedFolderPaths, Set<String> selectedComicKeys
});


@override $SearchStatusStateCopyWith<$Res>? get search;

}
/// @nodoc
class __$FolderShelfStateCopyWithImpl<$Res>
    implements _$FolderShelfStateCopyWith<$Res> {
  __$FolderShelfStateCopyWithImpl(this._self, this._then);

  final _FolderShelfState _self;
  final $Res Function(_FolderShelfState) _then;

/// Create a copy of FolderShelfState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? mode = null,Object? currentPath = null,Object? hideFolders = null,Object? hideFolderComics = null,Object? folders = null,Object? folderComicCounts = null,Object? folderCovers = null,Object? comics = null,Object? comicSearchTexts = null,Object? unreadComicKeys = null,Object? search = freezed,Object? isLoading = null,Object? isLoadingMore = null,Object? nextOffset = null,Object? hasMore = null,Object? error = freezed,Object? sortAscending = null,Object? selectionMode = null,Object? selectedFolderPaths = null,Object? selectedComicKeys = null,}) {
  return _then(_FolderShelfState(
mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as ShelfPageMode,currentPath: null == currentPath ? _self.currentPath : currentPath // ignore: cast_nullable_to_non_nullable
as String,hideFolders: null == hideFolders ? _self.hideFolders : hideFolders // ignore: cast_nullable_to_non_nullable
as bool,hideFolderComics: null == hideFolderComics ? _self.hideFolderComics : hideFolderComics // ignore: cast_nullable_to_non_nullable
as bool,folders: null == folders ? _self._folders : folders // ignore: cast_nullable_to_non_nullable
as List<ComicFolder>,folderComicCounts: null == folderComicCounts ? _self._folderComicCounts : folderComicCounts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,folderCovers: null == folderCovers ? _self._folderCovers : folderCovers // ignore: cast_nullable_to_non_nullable
as Map<String, ComicSimplifyEntryInfo>,comics: null == comics ? _self._comics : comics // ignore: cast_nullable_to_non_nullable
as List<ComicSimplifyEntryInfo>,comicSearchTexts: null == comicSearchTexts ? _self._comicSearchTexts : comicSearchTexts // ignore: cast_nullable_to_non_nullable
as Map<String, String>,unreadComicKeys: null == unreadComicKeys ? _self._unreadComicKeys : unreadComicKeys // ignore: cast_nullable_to_non_nullable
as Set<String>,search: freezed == search ? _self.search : search // ignore: cast_nullable_to_non_nullable
as SearchStatusState?,isLoading: null == isLoading ? _self.isLoading : isLoading // ignore: cast_nullable_to_non_nullable
as bool,isLoadingMore: null == isLoadingMore ? _self.isLoadingMore : isLoadingMore // ignore: cast_nullable_to_non_nullable
as bool,nextOffset: null == nextOffset ? _self.nextOffset : nextOffset // ignore: cast_nullable_to_non_nullable
as int,hasMore: null == hasMore ? _self.hasMore : hasMore // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,sortAscending: null == sortAscending ? _self.sortAscending : sortAscending // ignore: cast_nullable_to_non_nullable
as bool,selectionMode: null == selectionMode ? _self.selectionMode : selectionMode // ignore: cast_nullable_to_non_nullable
as bool,selectedFolderPaths: null == selectedFolderPaths ? _self._selectedFolderPaths : selectedFolderPaths // ignore: cast_nullable_to_non_nullable
as Set<String>,selectedComicKeys: null == selectedComicKeys ? _self._selectedComicKeys : selectedComicKeys // ignore: cast_nullable_to_non_nullable
as Set<String>,
  ));
}

/// Create a copy of FolderShelfState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SearchStatusStateCopyWith<$Res>? get search {
    if (_self.search == null) {
    return null;
  }

  return $SearchStatusStateCopyWith<$Res>(_self.search!, (value) {
    return _then(_self.copyWith(search: value));
  });
}
}

// dart format on
