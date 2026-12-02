// dart format width=80
// GENERATED CODE - DO NOT MODIFY BY HAND

// **************************************************************************
// AutoRouterGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:async' as _i73;

import 'package:auto_route/auto_route.dart' as _i63;
import 'package:collection/collection.dart' as _i68;
import 'package:flutter/foundation.dart' as _i64;
import 'package:flutter/rendering.dart' as _i76;
import 'package:material_ui/material_ui.dart' as _i66;
import 'package:zephyr/cubit/string_select.dart' as _i71;
import 'package:zephyr/debug/coreml_upscale_debug_page.dart' as _i19;
import 'package:zephyr/debug/qjs_runtime_debug_page.dart' as _i45;
import 'package:zephyr/debug/show_color.dart' as _i51;
import 'package:zephyr/page/about/view/about_page.dart' as _i1;
import 'package:zephyr/page/app_bootstrap_page.dart' as _i3;
import 'package:zephyr/page/bookshelf/view/bookshelf_page.dart' as _i5;
import 'package:zephyr/page/change_log_page.dart' as _i9;
import 'package:zephyr/page/comic_edit/view/comic_edit_page.dart' as _i11;
import 'package:zephyr/page/comic_follow/view/comic_follow_page.dart' as _i12;
import 'package:zephyr/page/comic_info/view/comic_info.dart' as _i13;
import 'package:zephyr/page/comic_list/models/comic_list_scene.dart' as _i69;
import 'package:zephyr/page/comic_list/view/comic_list_page.dart' as _i14;
import 'package:zephyr/page/comic_read/type/chapter_extern.dart' as _i70;
import 'package:zephyr/page/comic_read/view/comic_read.dart' as _i15;
import 'package:zephyr/page/comments/view/comments.dart' as _i16;
import 'package:zephyr/page/comments/view/plugin_comments_scaffold.dart'
    as _i40;
import 'package:zephyr/page/discover/view/discover_page.dart' as _i22;
import 'package:zephyr/page/donwload_task/view/download_task.dart' as _i25;
import 'package:zephyr/page/download/models/unified_comic_download.dart'
    as _i72;
import 'package:zephyr/page/download/view/download.dart' as _i24;
import 'package:zephyr/page/font_setting/view/font_setting_page.dart' as _i30;
import 'package:zephyr/page/login_page.dart' as _i33;
import 'package:zephyr/page/more/view/more.dart' as _i34;
import 'package:zephyr/page/navigation_bar.dart' as _i35;
import 'package:zephyr/page/plugin_function/view/plugin_function_page.dart'
    as _i42;
import 'package:zephyr/page/plugin_home/view/plugin_home_pages.dart' as _i39;
import 'package:zephyr/page/plugin_settings/view/plugin_detail_page.dart'
    as _i41;
import 'package:zephyr/page/plugin_settings/view/plugin_settings_page.dart'
    as _i43;
import 'package:zephyr/page/plugin_store/view/plugin_store_page.dart' as _i44;
import 'package:zephyr/page/search/cubit/search_cubit.dart' as _i75;
import 'package:zephyr/page/search/view/search_page.dart' as _i49;
import 'package:zephyr/page/search_aggregate/view/search_aggregate_result_page.dart'
    as _i47;
import 'package:zephyr/page/search_bookmark/view/search_bookmark_page.dart'
    as _i48;
import 'package:zephyr/page/search_result/bloc/search_bloc.dart' as _i74;
import 'package:zephyr/page/search_result/search_result.dart' as _i77;
import 'package:zephyr/page/search_result/view/search_result_page.dart' as _i50;
import 'package:zephyr/page/setting/bookshelf/bookshelf_setting_page.dart'
    as _i6;
import 'package:zephyr/page/setting/cache/cache_setting_page.dart' as _i8;
import 'package:zephyr/page/setting/data_backup/data_backup_page.dart' as _i20;
import 'package:zephyr/page/setting/global/app_behavior_setting_page.dart'
    as _i2;
import 'package:zephyr/page/setting/global/appearance_setting_page.dart' as _i4;
import 'package:zephyr/page/setting/global/comic_detail_setting_page.dart'
    as _i10;
import 'package:zephyr/page/setting/global/content_network_setting_page.dart'
    as _i17;
import 'package:zephyr/page/setting/global/context_menu_setting_page.dart'
    as _i18;
import 'package:zephyr/page/setting/global/debug_setting_page.dart' as _i21;
import 'package:zephyr/page/setting/global/doh_setting_page.dart' as _i23;
import 'package:zephyr/page/setting/global/eink_setting_page.dart' as _i26;
import 'package:zephyr/page/setting/global/favorite_artist_setting_page.dart'
    as _i27;
import 'package:zephyr/page/setting/global/favorite_tag_setting_page.dart'
    as _i28;
import 'package:zephyr/page/setting/global/file_manager_setting_page.dart'
    as _i29;
import 'package:zephyr/page/setting/global/global_setting.dart' as _i32;
import 'package:zephyr/page/setting/global/notify_setting_page.dart' as _i36;
import 'package:zephyr/page/setting/global/storage_setting_page.dart' as _i52;
import 'package:zephyr/page/setting/global/swimlane_panel_setting_page.dart'
    as _i53;
import 'package:zephyr/page/setting/global/sync_setting_page.dart' as _i54;
import 'package:zephyr/page/setting/global/toast_setting_page.dart' as _i56;
import 'package:zephyr/page/setting/global/workspace_layout_setting_page.dart'
    as _i59;
import 'package:zephyr/page/setting/ocr/ocr_setting_page.dart' as _i37;
import 'package:zephyr/page/setting/operation_binding/operation_binding_setting_page.dart'
    as _i38;
import 'package:zephyr/page/setting/real_sr/real_sr_setting_page.dart' as _i46;
import 'package:zephyr/page/theme_color/view/theme_color_page.dart' as _i55;
import 'package:zephyr/page/webdav_sync/view/webdav_sync_page.dart' as _i57;
import 'package:zephyr/page/webview_page.dart' as _i58;
import 'package:zephyr/type/enum.dart' as _i67;
import 'package:zephyr/widgets/full_screen_image_view.dart' as _i31;
import 'package:zephyr/workspace/breeze_workspace_page.dart' as _i7;
import 'package:zephyr/workspace/mobile/workspace_mobile_card_page.dart'
    as _i60;
import 'package:zephyr/workspace/mobile/workspace_mobile_home_page.dart'
    as _i61;
import 'package:zephyr/workspace/mobile/workspace_mobile_insights_page.dart'
    as _i62;
import 'package:zephyr/workspace/service/workspace_layout_store.dart' as _i65;

/// generated route for
/// [_i1.AboutPage]
class AboutRoute extends _i63.PageRouteInfo<void> {
  const AboutRoute({List<_i63.PageRouteInfo>? children})
    : super(AboutRoute.name, initialChildren: children);

  static const String name = 'AboutRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i1.AboutPage();
    },
  );
}

/// generated route for
/// [_i2.AppBehaviorSettingPage]
class AppBehaviorSettingRoute extends _i63.PageRouteInfo<void> {
  const AppBehaviorSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(AppBehaviorSettingRoute.name, initialChildren: children);

  static const String name = 'AppBehaviorSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i2.AppBehaviorSettingPage();
    },
  );
}

/// generated route for
/// [_i3.AppBootstrapPage]
class AppBootstrapRoute extends _i63.PageRouteInfo<void> {
  const AppBootstrapRoute({List<_i63.PageRouteInfo>? children})
    : super(AppBootstrapRoute.name, initialChildren: children);

  static const String name = 'AppBootstrapRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i3.AppBootstrapPage();
    },
  );
}

/// generated route for
/// [_i4.AppearanceSettingPage]
class AppearanceSettingRoute extends _i63.PageRouteInfo<void> {
  const AppearanceSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(AppearanceSettingRoute.name, initialChildren: children);

  static const String name = 'AppearanceSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i4.AppearanceSettingPage();
    },
  );
}

/// generated route for
/// [_i5.BookshelfPage]
class BookshelfRoute extends _i63.PageRouteInfo<void> {
  const BookshelfRoute({List<_i63.PageRouteInfo>? children})
    : super(BookshelfRoute.name, initialChildren: children);

  static const String name = 'BookshelfRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i5.BookshelfPage();
    },
  );
}

/// generated route for
/// [_i6.BookshelfSettingPage]
class BookshelfSettingRoute extends _i63.PageRouteInfo<void> {
  const BookshelfSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(BookshelfSettingRoute.name, initialChildren: children);

  static const String name = 'BookshelfSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i6.BookshelfSettingPage();
    },
  );
}

/// generated route for
/// [_i7.BreezeWorkspacePage]
class BreezeWorkspaceRoute
    extends _i63.PageRouteInfo<BreezeWorkspaceRouteArgs> {
  BreezeWorkspaceRoute({
    _i64.Key? key,
    _i65.WorkspaceLayoutStore? store,
    _i66.Widget Function(String)? debugLaneContentBuilder,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         BreezeWorkspaceRoute.name,
         args: BreezeWorkspaceRouteArgs(
           key: key,
           store: store,
           debugLaneContentBuilder: debugLaneContentBuilder,
         ),
         initialChildren: children,
       );

  static const String name = 'BreezeWorkspaceRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<BreezeWorkspaceRouteArgs>(
        orElse: () => const BreezeWorkspaceRouteArgs(),
      );
      return _i7.BreezeWorkspacePage(
        key: args.key,
        store: args.store,
        debugLaneContentBuilder: args.debugLaneContentBuilder,
      );
    },
  );
}

class BreezeWorkspaceRouteArgs {
  const BreezeWorkspaceRouteArgs({
    this.key,
    this.store,
    this.debugLaneContentBuilder,
  });

  final _i64.Key? key;

  final _i65.WorkspaceLayoutStore? store;

  final _i66.Widget Function(String)? debugLaneContentBuilder;

  @override
  String toString() {
    return 'BreezeWorkspaceRouteArgs{key: $key, store: $store, debugLaneContentBuilder: $debugLaneContentBuilder}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! BreezeWorkspaceRouteArgs) return false;
    return key == other.key && store == other.store;
  }

  @override
  int get hashCode => key.hashCode ^ store.hashCode;
}

/// generated route for
/// [_i8.CacheSettingPage]
class CacheSettingRoute extends _i63.PageRouteInfo<void> {
  const CacheSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(CacheSettingRoute.name, initialChildren: children);

  static const String name = 'CacheSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i8.CacheSettingPage();
    },
  );
}

/// generated route for
/// [_i9.ChangelogPage]
class ChangelogRoute extends _i63.PageRouteInfo<void> {
  const ChangelogRoute({List<_i63.PageRouteInfo>? children})
    : super(ChangelogRoute.name, initialChildren: children);

  static const String name = 'ChangelogRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i9.ChangelogPage();
    },
  );
}

/// generated route for
/// [_i10.ComicDetailSettingPage]
class ComicDetailSettingRoute extends _i63.PageRouteInfo<void> {
  const ComicDetailSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(ComicDetailSettingRoute.name, initialChildren: children);

  static const String name = 'ComicDetailSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i10.ComicDetailSettingPage();
    },
  );
}

/// generated route for
/// [_i11.ComicEditPage]
class ComicEditRoute extends _i63.PageRouteInfo<ComicEditRouteArgs> {
  ComicEditRoute({
    _i66.Key? key,
    required String from,
    required String comicId,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         ComicEditRoute.name,
         args: ComicEditRouteArgs(key: key, from: from, comicId: comicId),
         initialChildren: children,
       );

  static const String name = 'ComicEditRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<ComicEditRouteArgs>();
      return _i11.ComicEditPage(
        key: args.key,
        from: args.from,
        comicId: args.comicId,
      );
    },
  );
}

class ComicEditRouteArgs {
  const ComicEditRouteArgs({
    this.key,
    required this.from,
    required this.comicId,
  });

  final _i66.Key? key;

  final String from;

  final String comicId;

  @override
  String toString() {
    return 'ComicEditRouteArgs{key: $key, from: $from, comicId: $comicId}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ComicEditRouteArgs) return false;
    return key == other.key && from == other.from && comicId == other.comicId;
  }

  @override
  int get hashCode => key.hashCode ^ from.hashCode ^ comicId.hashCode;
}

/// generated route for
/// [_i12.ComicFollowPage]
class ComicFollowRoute extends _i63.PageRouteInfo<void> {
  const ComicFollowRoute({List<_i63.PageRouteInfo>? children})
    : super(ComicFollowRoute.name, initialChildren: children);

  static const String name = 'ComicFollowRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i12.ComicFollowPage();
    },
  );
}

/// generated route for
/// [_i13.ComicInfoPage]
class ComicInfoRoute extends _i63.PageRouteInfo<ComicInfoRouteArgs> {
  ComicInfoRoute({
    _i64.Key? key,
    required String comicId,
    required String from,
    required _i67.ComicEntryType type,
    Map<String, dynamic>? extern,
    String? collectionTargetId,
    String? collectionTargetName,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         ComicInfoRoute.name,
         args: ComicInfoRouteArgs(
           key: key,
           comicId: comicId,
           from: from,
           type: type,
           extern: extern,
           collectionTargetId: collectionTargetId,
           collectionTargetName: collectionTargetName,
         ),
         initialChildren: children,
       );

  static const String name = 'ComicInfoRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<ComicInfoRouteArgs>();
      return _i13.ComicInfoPage(
        key: args.key,
        comicId: args.comicId,
        from: args.from,
        type: args.type,
        extern: args.extern,
        collectionTargetId: args.collectionTargetId,
        collectionTargetName: args.collectionTargetName,
      );
    },
  );
}

class ComicInfoRouteArgs {
  const ComicInfoRouteArgs({
    this.key,
    required this.comicId,
    required this.from,
    required this.type,
    this.extern,
    this.collectionTargetId,
    this.collectionTargetName,
  });

  final _i64.Key? key;

  final String comicId;

  final String from;

  final _i67.ComicEntryType type;

  final Map<String, dynamic>? extern;

  final String? collectionTargetId;

  final String? collectionTargetName;

  @override
  String toString() {
    return 'ComicInfoRouteArgs{key: $key, comicId: $comicId, from: $from, type: $type, extern: $extern, collectionTargetId: $collectionTargetId, collectionTargetName: $collectionTargetName}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ComicInfoRouteArgs) return false;
    return key == other.key &&
        comicId == other.comicId &&
        from == other.from &&
        type == other.type &&
        const _i68.MapEquality<String, dynamic>().equals(
          extern,
          other.extern,
        ) &&
        collectionTargetId == other.collectionTargetId &&
        collectionTargetName == other.collectionTargetName;
  }

  @override
  int get hashCode =>
      key.hashCode ^
      comicId.hashCode ^
      from.hashCode ^
      type.hashCode ^
      const _i68.MapEquality<String, dynamic>().hash(extern) ^
      collectionTargetId.hashCode ^
      collectionTargetName.hashCode;
}

/// generated route for
/// [_i14.ComicListPage]
class ComicListRoute extends _i63.PageRouteInfo<ComicListRouteArgs> {
  ComicListRoute({
    _i66.Key? key,
    String? title,
    _i69.ComicListScene? scene,
    String? sceneSource,
    String? sceneBundleFnPath,
    String? sceneBundleFnPathFallback,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         ComicListRoute.name,
         args: ComicListRouteArgs(
           key: key,
           title: title,
           scene: scene,
           sceneSource: sceneSource,
           sceneBundleFnPath: sceneBundleFnPath,
           sceneBundleFnPathFallback: sceneBundleFnPathFallback,
         ),
         initialChildren: children,
       );

  static const String name = 'ComicListRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<ComicListRouteArgs>(
        orElse: () => const ComicListRouteArgs(),
      );
      return _i14.ComicListPage(
        key: args.key,
        title: args.title,
        scene: args.scene,
        sceneSource: args.sceneSource,
        sceneBundleFnPath: args.sceneBundleFnPath,
        sceneBundleFnPathFallback: args.sceneBundleFnPathFallback,
      );
    },
  );
}

class ComicListRouteArgs {
  const ComicListRouteArgs({
    this.key,
    this.title,
    this.scene,
    this.sceneSource,
    this.sceneBundleFnPath,
    this.sceneBundleFnPathFallback,
  });

  final _i66.Key? key;

  final String? title;

  final _i69.ComicListScene? scene;

  final String? sceneSource;

  final String? sceneBundleFnPath;

  final String? sceneBundleFnPathFallback;

  @override
  String toString() {
    return 'ComicListRouteArgs{key: $key, title: $title, scene: $scene, sceneSource: $sceneSource, sceneBundleFnPath: $sceneBundleFnPath, sceneBundleFnPathFallback: $sceneBundleFnPathFallback}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ComicListRouteArgs) return false;
    return key == other.key &&
        title == other.title &&
        scene == other.scene &&
        sceneSource == other.sceneSource &&
        sceneBundleFnPath == other.sceneBundleFnPath &&
        sceneBundleFnPathFallback == other.sceneBundleFnPathFallback;
  }

  @override
  int get hashCode =>
      key.hashCode ^
      title.hashCode ^
      scene.hashCode ^
      sceneSource.hashCode ^
      sceneBundleFnPath.hashCode ^
      sceneBundleFnPathFallback.hashCode;
}

/// generated route for
/// [_i15.ComicReadPage]
class ComicReadRoute extends _i63.PageRouteInfo<ComicReadRouteArgs> {
  ComicReadRoute({
    _i64.Key? key,
    required String comicId,
    required int order,
    String chapterId = '',
    String requestId = '',
    String storageChapterId = '',
    String logicalKey = '',
    _i70.ChapterExtern chapterExtern = const {},
    required int epsNumber,
    required String from,
    required _i71.StringSelectCubit stringSelectCubit,
    required _i67.ComicEntryType type,
    required dynamic comicInfo,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         ComicReadRoute.name,
         args: ComicReadRouteArgs(
           key: key,
           comicId: comicId,
           order: order,
           chapterId: chapterId,
           requestId: requestId,
           storageChapterId: storageChapterId,
           logicalKey: logicalKey,
           chapterExtern: chapterExtern,
           epsNumber: epsNumber,
           from: from,
           stringSelectCubit: stringSelectCubit,
           type: type,
           comicInfo: comicInfo,
         ),
         initialChildren: children,
       );

  static const String name = 'ComicReadRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<ComicReadRouteArgs>();
      return _i15.ComicReadPage(
        key: args.key,
        comicId: args.comicId,
        order: args.order,
        chapterId: args.chapterId,
        requestId: args.requestId,
        storageChapterId: args.storageChapterId,
        logicalKey: args.logicalKey,
        chapterExtern: args.chapterExtern,
        epsNumber: args.epsNumber,
        from: args.from,
        stringSelectCubit: args.stringSelectCubit,
        type: args.type,
        comicInfo: args.comicInfo,
      );
    },
  );
}

class ComicReadRouteArgs {
  const ComicReadRouteArgs({
    this.key,
    required this.comicId,
    required this.order,
    this.chapterId = '',
    this.requestId = '',
    this.storageChapterId = '',
    this.logicalKey = '',
    this.chapterExtern = const {},
    required this.epsNumber,
    required this.from,
    required this.stringSelectCubit,
    required this.type,
    required this.comicInfo,
  });

  final _i64.Key? key;

  final String comicId;

  final int order;

  final String chapterId;

  final String requestId;

  final String storageChapterId;

  final String logicalKey;

  final _i70.ChapterExtern chapterExtern;

  final int epsNumber;

  final String from;

  final _i71.StringSelectCubit stringSelectCubit;

  final _i67.ComicEntryType type;

  final dynamic comicInfo;

  @override
  String toString() {
    return 'ComicReadRouteArgs{key: $key, comicId: $comicId, order: $order, chapterId: $chapterId, requestId: $requestId, storageChapterId: $storageChapterId, logicalKey: $logicalKey, chapterExtern: $chapterExtern, epsNumber: $epsNumber, from: $from, stringSelectCubit: $stringSelectCubit, type: $type, comicInfo: $comicInfo}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ComicReadRouteArgs) return false;
    return key == other.key &&
        comicId == other.comicId &&
        order == other.order &&
        chapterId == other.chapterId &&
        requestId == other.requestId &&
        storageChapterId == other.storageChapterId &&
        logicalKey == other.logicalKey &&
        chapterExtern == other.chapterExtern &&
        epsNumber == other.epsNumber &&
        from == other.from &&
        stringSelectCubit == other.stringSelectCubit &&
        type == other.type &&
        comicInfo == other.comicInfo;
  }

  @override
  int get hashCode =>
      key.hashCode ^
      comicId.hashCode ^
      order.hashCode ^
      chapterId.hashCode ^
      requestId.hashCode ^
      storageChapterId.hashCode ^
      logicalKey.hashCode ^
      chapterExtern.hashCode ^
      epsNumber.hashCode ^
      from.hashCode ^
      stringSelectCubit.hashCode ^
      type.hashCode ^
      comicInfo.hashCode;
}

/// generated route for
/// [_i16.CommentsPage]
class CommentsRoute extends _i63.PageRouteInfo<CommentsRouteArgs> {
  CommentsRoute({
    _i66.Key? key,
    required String comicId,
    required String comicTitle,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         CommentsRoute.name,
         args: CommentsRouteArgs(
           key: key,
           comicId: comicId,
           comicTitle: comicTitle,
         ),
         initialChildren: children,
       );

  static const String name = 'CommentsRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<CommentsRouteArgs>();
      return _i16.CommentsPage(
        key: args.key,
        comicId: args.comicId,
        comicTitle: args.comicTitle,
      );
    },
  );
}

class CommentsRouteArgs {
  const CommentsRouteArgs({
    this.key,
    required this.comicId,
    required this.comicTitle,
  });

  final _i66.Key? key;

  final String comicId;

  final String comicTitle;

  @override
  String toString() {
    return 'CommentsRouteArgs{key: $key, comicId: $comicId, comicTitle: $comicTitle}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! CommentsRouteArgs) return false;
    return key == other.key &&
        comicId == other.comicId &&
        comicTitle == other.comicTitle;
  }

  @override
  int get hashCode => key.hashCode ^ comicId.hashCode ^ comicTitle.hashCode;
}

/// generated route for
/// [_i17.ContentNetworkSettingPage]
class ContentNetworkSettingRoute extends _i63.PageRouteInfo<void> {
  const ContentNetworkSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(ContentNetworkSettingRoute.name, initialChildren: children);

  static const String name = 'ContentNetworkSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i17.ContentNetworkSettingPage();
    },
  );
}

/// generated route for
/// [_i18.ContextMenuSettingPage]
class ContextMenuSettingRoute extends _i63.PageRouteInfo<void> {
  const ContextMenuSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(ContextMenuSettingRoute.name, initialChildren: children);

  static const String name = 'ContextMenuSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i18.ContextMenuSettingPage();
    },
  );
}

/// generated route for
/// [_i19.CoreMLUpscaleDebugPage]
class CoreMLUpscaleDebugRoute extends _i63.PageRouteInfo<void> {
  const CoreMLUpscaleDebugRoute({List<_i63.PageRouteInfo>? children})
    : super(CoreMLUpscaleDebugRoute.name, initialChildren: children);

  static const String name = 'CoreMLUpscaleDebugRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i19.CoreMLUpscaleDebugPage();
    },
  );
}

/// generated route for
/// [_i20.DataBackupPage]
class DataBackupRoute extends _i63.PageRouteInfo<void> {
  const DataBackupRoute({List<_i63.PageRouteInfo>? children})
    : super(DataBackupRoute.name, initialChildren: children);

  static const String name = 'DataBackupRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i20.DataBackupPage();
    },
  );
}

/// generated route for
/// [_i21.DebugSettingPage]
class DebugSettingRoute extends _i63.PageRouteInfo<void> {
  const DebugSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(DebugSettingRoute.name, initialChildren: children);

  static const String name = 'DebugSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i21.DebugSettingPage();
    },
  );
}

/// generated route for
/// [_i22.DiscoverPage]
class DiscoverRoute extends _i63.PageRouteInfo<void> {
  const DiscoverRoute({List<_i63.PageRouteInfo>? children})
    : super(DiscoverRoute.name, initialChildren: children);

  static const String name = 'DiscoverRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i22.DiscoverPage();
    },
  );
}

/// generated route for
/// [_i23.DohSettingPage]
class DohSettingRoute extends _i63.PageRouteInfo<void> {
  const DohSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(DohSettingRoute.name, initialChildren: children);

  static const String name = 'DohSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i23.DohSettingPage();
    },
  );
}

/// generated route for
/// [_i24.DownloadPage]
class DownloadRoute extends _i63.PageRouteInfo<DownloadRouteArgs> {
  DownloadRoute({
    _i66.Key? key,
    required _i72.UnifiedComicDownloadInfo downloadInfo,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         DownloadRoute.name,
         args: DownloadRouteArgs(key: key, downloadInfo: downloadInfo),
         initialChildren: children,
       );

  static const String name = 'DownloadRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<DownloadRouteArgs>();
      return _i24.DownloadPage(key: args.key, downloadInfo: args.downloadInfo);
    },
  );
}

class DownloadRouteArgs {
  const DownloadRouteArgs({this.key, required this.downloadInfo});

  final _i66.Key? key;

  final _i72.UnifiedComicDownloadInfo downloadInfo;

  @override
  String toString() {
    return 'DownloadRouteArgs{key: $key, downloadInfo: $downloadInfo}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! DownloadRouteArgs) return false;
    return key == other.key && downloadInfo == other.downloadInfo;
  }

  @override
  int get hashCode => key.hashCode ^ downloadInfo.hashCode;
}

/// generated route for
/// [_i25.DownloadTaskPage]
class DownloadTaskRoute extends _i63.PageRouteInfo<void> {
  const DownloadTaskRoute({List<_i63.PageRouteInfo>? children})
    : super(DownloadTaskRoute.name, initialChildren: children);

  static const String name = 'DownloadTaskRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i25.DownloadTaskPage();
    },
  );
}

/// generated route for
/// [_i26.EInkSettingPage]
class EInkSettingRoute extends _i63.PageRouteInfo<void> {
  const EInkSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(EInkSettingRoute.name, initialChildren: children);

  static const String name = 'EInkSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i26.EInkSettingPage();
    },
  );
}

/// generated route for
/// [_i27.FavoriteArtistSettingPage]
class FavoriteArtistSettingRoute extends _i63.PageRouteInfo<void> {
  const FavoriteArtistSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(FavoriteArtistSettingRoute.name, initialChildren: children);

  static const String name = 'FavoriteArtistSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i27.FavoriteArtistSettingPage();
    },
  );
}

/// generated route for
/// [_i28.FavoriteTagSettingPage]
class FavoriteTagSettingRoute extends _i63.PageRouteInfo<void> {
  const FavoriteTagSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(FavoriteTagSettingRoute.name, initialChildren: children);

  static const String name = 'FavoriteTagSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i28.FavoriteTagSettingPage();
    },
  );
}

/// generated route for
/// [_i29.FileManagerSettingPage]
class FileManagerSettingRoute extends _i63.PageRouteInfo<void> {
  const FileManagerSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(FileManagerSettingRoute.name, initialChildren: children);

  static const String name = 'FileManagerSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i29.FileManagerSettingPage();
    },
  );
}

/// generated route for
/// [_i30.FontSettingPage]
class FontSettingRoute extends _i63.PageRouteInfo<void> {
  const FontSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(FontSettingRoute.name, initialChildren: children);

  static const String name = 'FontSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i30.FontSettingPage();
    },
  );
}

/// generated route for
/// [_i31.FullScreenImagePage]
class FullRouteImageRoute extends _i63.PageRouteInfo<FullRouteImageRouteArgs> {
  FullRouteImageRoute({
    _i66.Key? key,
    required String imagePath,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         FullRouteImageRoute.name,
         args: FullRouteImageRouteArgs(key: key, imagePath: imagePath),
         initialChildren: children,
       );

  static const String name = 'FullRouteImageRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<FullRouteImageRouteArgs>();
      return _i31.FullScreenImagePage(key: args.key, imagePath: args.imagePath);
    },
  );
}

class FullRouteImageRouteArgs {
  const FullRouteImageRouteArgs({this.key, required this.imagePath});

  final _i66.Key? key;

  final String imagePath;

  @override
  String toString() {
    return 'FullRouteImageRouteArgs{key: $key, imagePath: $imagePath}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! FullRouteImageRouteArgs) return false;
    return key == other.key && imagePath == other.imagePath;
  }

  @override
  int get hashCode => key.hashCode ^ imagePath.hashCode;
}

/// generated route for
/// [_i32.GlobalSettingPage]
class GlobalSettingRoute extends _i63.PageRouteInfo<void> {
  const GlobalSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(GlobalSettingRoute.name, initialChildren: children);

  static const String name = 'GlobalSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i32.GlobalSettingPage();
    },
  );
}

/// generated route for
/// [_i33.LoginPage]
class LoginRoute extends _i63.PageRouteInfo<LoginRouteArgs> {
  LoginRoute({_i66.Key? key, String? from, List<_i63.PageRouteInfo>? children})
    : super(
        LoginRoute.name,
        args: LoginRouteArgs(key: key, from: from),
        initialChildren: children,
      );

  static const String name = 'LoginRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<LoginRouteArgs>(
        orElse: () => const LoginRouteArgs(),
      );
      return _i33.LoginPage(key: args.key, from: args.from);
    },
  );
}

class LoginRouteArgs {
  const LoginRouteArgs({this.key, this.from});

  final _i66.Key? key;

  final String? from;

  @override
  String toString() {
    return 'LoginRouteArgs{key: $key, from: $from}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! LoginRouteArgs) return false;
    return key == other.key && from == other.from;
  }

  @override
  int get hashCode => key.hashCode ^ from.hashCode;
}

/// generated route for
/// [_i34.MorePage]
class MoreRoute extends _i63.PageRouteInfo<void> {
  const MoreRoute({List<_i63.PageRouteInfo>? children})
    : super(MoreRoute.name, initialChildren: children);

  static const String name = 'MoreRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i34.MorePage();
    },
  );
}

/// generated route for
/// [_i35.NavigationBar]
class NavigationBar extends _i63.PageRouteInfo<void> {
  const NavigationBar({List<_i63.PageRouteInfo>? children})
    : super(NavigationBar.name, initialChildren: children);

  static const String name = 'NavigationBar';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i35.NavigationBar();
    },
  );
}

/// generated route for
/// [_i36.NotifySettingPage]
class NotifySettingRoute extends _i63.PageRouteInfo<void> {
  const NotifySettingRoute({List<_i63.PageRouteInfo>? children})
    : super(NotifySettingRoute.name, initialChildren: children);

  static const String name = 'NotifySettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i36.NotifySettingPage();
    },
  );
}

/// generated route for
/// [_i37.OcrSettingPage]
class OcrSettingRoute extends _i63.PageRouteInfo<void> {
  const OcrSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(OcrSettingRoute.name, initialChildren: children);

  static const String name = 'OcrSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i37.OcrSettingPage();
    },
  );
}

/// generated route for
/// [_i38.OperationBindingSettingPage]
class OperationBindingSettingRoute extends _i63.PageRouteInfo<void> {
  const OperationBindingSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(OperationBindingSettingRoute.name, initialChildren: children);

  static const String name = 'OperationBindingSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i38.OperationBindingSettingPage();
    },
  );
}

/// generated route for
/// [_i39.PluginCloudFavoritePage]
class PluginCloudFavoriteRoute extends _i63.PageRouteInfo<void> {
  const PluginCloudFavoriteRoute({List<_i63.PageRouteInfo>? children})
    : super(PluginCloudFavoriteRoute.name, initialChildren: children);

  static const String name = 'PluginCloudFavoriteRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i39.PluginCloudFavoritePage();
    },
  );
}

/// generated route for
/// [_i40.PluginCommentsScaffold]
class PluginCommentsScaffoldRoute
    extends _i63.PageRouteInfo<PluginCommentsScaffoldRouteArgs> {
  PluginCommentsScaffoldRoute({
    _i66.Key? key,
    required String from,
    required String comicId,
    required String comicTitle,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         PluginCommentsScaffoldRoute.name,
         args: PluginCommentsScaffoldRouteArgs(
           key: key,
           from: from,
           comicId: comicId,
           comicTitle: comicTitle,
         ),
         initialChildren: children,
       );

  static const String name = 'PluginCommentsScaffoldRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<PluginCommentsScaffoldRouteArgs>();
      return _i40.PluginCommentsScaffold(
        key: args.key,
        from: args.from,
        comicId: args.comicId,
        comicTitle: args.comicTitle,
      );
    },
  );
}

class PluginCommentsScaffoldRouteArgs {
  const PluginCommentsScaffoldRouteArgs({
    this.key,
    required this.from,
    required this.comicId,
    required this.comicTitle,
  });

  final _i66.Key? key;

  final String from;

  final String comicId;

  final String comicTitle;

  @override
  String toString() {
    return 'PluginCommentsScaffoldRouteArgs{key: $key, from: $from, comicId: $comicId, comicTitle: $comicTitle}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! PluginCommentsScaffoldRouteArgs) return false;
    return key == other.key &&
        from == other.from &&
        comicId == other.comicId &&
        comicTitle == other.comicTitle;
  }

  @override
  int get hashCode =>
      key.hashCode ^ from.hashCode ^ comicId.hashCode ^ comicTitle.hashCode;
}

/// generated route for
/// [_i41.PluginDetailPage]
class PluginDetailRoute extends _i63.PageRouteInfo<PluginDetailRouteArgs> {
  PluginDetailRoute({
    _i66.Key? key,
    required String from,
    required String pluginUuid,
    required String pluginDisplayName,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         PluginDetailRoute.name,
         args: PluginDetailRouteArgs(
           key: key,
           from: from,
           pluginUuid: pluginUuid,
           pluginDisplayName: pluginDisplayName,
         ),
         initialChildren: children,
       );

  static const String name = 'PluginDetailRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<PluginDetailRouteArgs>();
      return _i41.PluginDetailPage(
        key: args.key,
        from: args.from,
        pluginUuid: args.pluginUuid,
        pluginDisplayName: args.pluginDisplayName,
      );
    },
  );
}

class PluginDetailRouteArgs {
  const PluginDetailRouteArgs({
    this.key,
    required this.from,
    required this.pluginUuid,
    required this.pluginDisplayName,
  });

  final _i66.Key? key;

  final String from;

  final String pluginUuid;

  final String pluginDisplayName;

  @override
  String toString() {
    return 'PluginDetailRouteArgs{key: $key, from: $from, pluginUuid: $pluginUuid, pluginDisplayName: $pluginDisplayName}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! PluginDetailRouteArgs) return false;
    return key == other.key &&
        from == other.from &&
        pluginUuid == other.pluginUuid &&
        pluginDisplayName == other.pluginDisplayName;
  }

  @override
  int get hashCode =>
      key.hashCode ^
      from.hashCode ^
      pluginUuid.hashCode ^
      pluginDisplayName.hashCode;
}

/// generated route for
/// [_i42.PluginFunctionPage]
class PluginFunctionRoute extends _i63.PageRouteInfo<PluginFunctionRouteArgs> {
  PluginFunctionRoute({
    _i66.Key? key,
    required String from,
    required String functionId,
    required String title,
    required _i73.Future<void> Function(Map<String, dynamic>) onAction,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         PluginFunctionRoute.name,
         args: PluginFunctionRouteArgs(
           key: key,
           from: from,
           functionId: functionId,
           title: title,
           onAction: onAction,
         ),
         initialChildren: children,
       );

  static const String name = 'PluginFunctionRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<PluginFunctionRouteArgs>();
      return _i42.PluginFunctionPage(
        key: args.key,
        from: args.from,
        functionId: args.functionId,
        title: args.title,
        onAction: args.onAction,
      );
    },
  );
}

class PluginFunctionRouteArgs {
  const PluginFunctionRouteArgs({
    this.key,
    required this.from,
    required this.functionId,
    required this.title,
    required this.onAction,
  });

  final _i66.Key? key;

  final String from;

  final String functionId;

  final String title;

  final _i73.Future<void> Function(Map<String, dynamic>) onAction;

  @override
  String toString() {
    return 'PluginFunctionRouteArgs{key: $key, from: $from, functionId: $functionId, title: $title, onAction: $onAction}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! PluginFunctionRouteArgs) return false;
    return key == other.key &&
        from == other.from &&
        functionId == other.functionId &&
        title == other.title;
  }

  @override
  int get hashCode =>
      key.hashCode ^ from.hashCode ^ functionId.hashCode ^ title.hashCode;
}

/// generated route for
/// [_i39.PluginHomePage]
class PluginHomeRoute extends _i63.PageRouteInfo<void> {
  const PluginHomeRoute({List<_i63.PageRouteInfo>? children})
    : super(PluginHomeRoute.name, initialChildren: children);

  static const String name = 'PluginHomeRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i39.PluginHomePage();
    },
  );
}

/// generated route for
/// [_i43.PluginSettingsPage]
class PluginSettingsRoute extends _i63.PageRouteInfo<PluginSettingsRouteArgs> {
  PluginSettingsRoute({
    _i66.Key? key,
    required String from,
    required String pluginUuid,
    required String pluginRuntimeName,
    required String pluginDisplayName,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         PluginSettingsRoute.name,
         args: PluginSettingsRouteArgs(
           key: key,
           from: from,
           pluginUuid: pluginUuid,
           pluginRuntimeName: pluginRuntimeName,
           pluginDisplayName: pluginDisplayName,
         ),
         initialChildren: children,
       );

  static const String name = 'PluginSettingsRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<PluginSettingsRouteArgs>();
      return _i43.PluginSettingsPage(
        key: args.key,
        from: args.from,
        pluginUuid: args.pluginUuid,
        pluginRuntimeName: args.pluginRuntimeName,
        pluginDisplayName: args.pluginDisplayName,
      );
    },
  );
}

class PluginSettingsRouteArgs {
  const PluginSettingsRouteArgs({
    this.key,
    required this.from,
    required this.pluginUuid,
    required this.pluginRuntimeName,
    required this.pluginDisplayName,
  });

  final _i66.Key? key;

  final String from;

  final String pluginUuid;

  final String pluginRuntimeName;

  final String pluginDisplayName;

  @override
  String toString() {
    return 'PluginSettingsRouteArgs{key: $key, from: $from, pluginUuid: $pluginUuid, pluginRuntimeName: $pluginRuntimeName, pluginDisplayName: $pluginDisplayName}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! PluginSettingsRouteArgs) return false;
    return key == other.key &&
        from == other.from &&
        pluginUuid == other.pluginUuid &&
        pluginRuntimeName == other.pluginRuntimeName &&
        pluginDisplayName == other.pluginDisplayName;
  }

  @override
  int get hashCode =>
      key.hashCode ^
      from.hashCode ^
      pluginUuid.hashCode ^
      pluginRuntimeName.hashCode ^
      pluginDisplayName.hashCode;
}

/// generated route for
/// [_i44.PluginStorePage]
class PluginStoreRoute extends _i63.PageRouteInfo<void> {
  const PluginStoreRoute({List<_i63.PageRouteInfo>? children})
    : super(PluginStoreRoute.name, initialChildren: children);

  static const String name = 'PluginStoreRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i44.PluginStorePage();
    },
  );
}

/// generated route for
/// [_i45.QjsRuntimeDebugPage]
class QjsRuntimeDebugRoute extends _i63.PageRouteInfo<void> {
  const QjsRuntimeDebugRoute({List<_i63.PageRouteInfo>? children})
    : super(QjsRuntimeDebugRoute.name, initialChildren: children);

  static const String name = 'QjsRuntimeDebugRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i45.QjsRuntimeDebugPage();
    },
  );
}

/// generated route for
/// [_i46.RealSrSettingPage]
class RealSrSettingRoute extends _i63.PageRouteInfo<void> {
  const RealSrSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(RealSrSettingRoute.name, initialChildren: children);

  static const String name = 'RealSrSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i46.RealSrSettingPage();
    },
  );
}

/// generated route for
/// [_i47.SearchAggregateResultPage]
class SearchAggregateResultRoute
    extends _i63.PageRouteInfo<SearchAggregateResultRouteArgs> {
  SearchAggregateResultRoute({
    _i66.Key? key,
    required _i74.SearchEvent searchEvent,
    _i75.SearchCubit? searchCubit,
    Map<String, bool> selectedSources = const {},
    List<_i63.PageRouteInfo>? children,
  }) : super(
         SearchAggregateResultRoute.name,
         args: SearchAggregateResultRouteArgs(
           key: key,
           searchEvent: searchEvent,
           searchCubit: searchCubit,
           selectedSources: selectedSources,
         ),
         initialChildren: children,
       );

  static const String name = 'SearchAggregateResultRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<SearchAggregateResultRouteArgs>();
      return _i63.WrappedRoute(
        child: _i47.SearchAggregateResultPage(
          key: args.key,
          searchEvent: args.searchEvent,
          searchCubit: args.searchCubit,
          selectedSources: args.selectedSources,
        ),
      );
    },
  );
}

class SearchAggregateResultRouteArgs {
  const SearchAggregateResultRouteArgs({
    this.key,
    required this.searchEvent,
    this.searchCubit,
    this.selectedSources = const {},
  });

  final _i66.Key? key;

  final _i74.SearchEvent searchEvent;

  final _i75.SearchCubit? searchCubit;

  final Map<String, bool> selectedSources;

  @override
  String toString() {
    return 'SearchAggregateResultRouteArgs{key: $key, searchEvent: $searchEvent, searchCubit: $searchCubit, selectedSources: $selectedSources}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! SearchAggregateResultRouteArgs) return false;
    return key == other.key &&
        searchEvent == other.searchEvent &&
        searchCubit == other.searchCubit &&
        const _i68.MapEquality<String, bool>().equals(
          selectedSources,
          other.selectedSources,
        );
  }

  @override
  int get hashCode =>
      key.hashCode ^
      searchEvent.hashCode ^
      searchCubit.hashCode ^
      const _i68.MapEquality<String, bool>().hash(selectedSources);
}

/// generated route for
/// [_i48.SearchBookmarkPage]
class SearchBookmarkRoute extends _i63.PageRouteInfo<void> {
  const SearchBookmarkRoute({List<_i63.PageRouteInfo>? children})
    : super(SearchBookmarkRoute.name, initialChildren: children);

  static const String name = 'SearchBookmarkRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i48.SearchBookmarkPage();
    },
  );
}

/// generated route for
/// [_i49.SearchPage]
class SearchRoute extends _i63.PageRouteInfo<SearchRouteArgs> {
  SearchRoute({
    _i66.Key? key,
    required _i75.SearchStates searchState,
    bool aggregateMode = true,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         SearchRoute.name,
         args: SearchRouteArgs(
           key: key,
           searchState: searchState,
           aggregateMode: aggregateMode,
         ),
         initialChildren: children,
       );

  static const String name = 'SearchRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<SearchRouteArgs>();
      return _i49.SearchPage(
        key: args.key,
        searchState: args.searchState,
        aggregateMode: args.aggregateMode,
      );
    },
  );
}

class SearchRouteArgs {
  const SearchRouteArgs({
    this.key,
    required this.searchState,
    this.aggregateMode = true,
  });

  final _i66.Key? key;

  final _i75.SearchStates searchState;

  final bool aggregateMode;

  @override
  String toString() {
    return 'SearchRouteArgs{key: $key, searchState: $searchState, aggregateMode: $aggregateMode}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! SearchRouteArgs) return false;
    return key == other.key &&
        searchState == other.searchState &&
        aggregateMode == other.aggregateMode;
  }

  @override
  int get hashCode =>
      key.hashCode ^ searchState.hashCode ^ aggregateMode.hashCode;
}

/// generated route for
/// [_i50.SearchResultPage]
class SearchResultRoute extends _i63.PageRouteInfo<SearchResultRouteArgs> {
  SearchResultRoute({
    _i76.Key? key,
    required _i77.SearchEvent searchEvent,
    _i75.SearchCubit? searchCubit,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         SearchResultRoute.name,
         args: SearchResultRouteArgs(
           key: key,
           searchEvent: searchEvent,
           searchCubit: searchCubit,
         ),
         initialChildren: children,
       );

  static const String name = 'SearchResultRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<SearchResultRouteArgs>();
      return _i63.WrappedRoute(
        child: _i50.SearchResultPage(
          key: args.key,
          searchEvent: args.searchEvent,
          searchCubit: args.searchCubit,
        ),
      );
    },
  );
}

class SearchResultRouteArgs {
  const SearchResultRouteArgs({
    this.key,
    required this.searchEvent,
    this.searchCubit,
  });

  final _i76.Key? key;

  final _i77.SearchEvent searchEvent;

  final _i75.SearchCubit? searchCubit;

  @override
  String toString() {
    return 'SearchResultRouteArgs{key: $key, searchEvent: $searchEvent, searchCubit: $searchCubit}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! SearchResultRouteArgs) return false;
    return key == other.key &&
        searchEvent == other.searchEvent &&
        searchCubit == other.searchCubit;
  }

  @override
  int get hashCode =>
      key.hashCode ^ searchEvent.hashCode ^ searchCubit.hashCode;
}

/// generated route for
/// [_i51.ShowColorPage]
class ShowColorRoute extends _i63.PageRouteInfo<void> {
  const ShowColorRoute({List<_i63.PageRouteInfo>? children})
    : super(ShowColorRoute.name, initialChildren: children);

  static const String name = 'ShowColorRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i51.ShowColorPage();
    },
  );
}

/// generated route for
/// [_i52.StorageSettingPage]
class StorageSettingRoute extends _i63.PageRouteInfo<void> {
  const StorageSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(StorageSettingRoute.name, initialChildren: children);

  static const String name = 'StorageSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i52.StorageSettingPage();
    },
  );
}

/// generated route for
/// [_i53.SwimlanePanelSettingPage]
class SwimlanePanelSettingRoute extends _i63.PageRouteInfo<void> {
  const SwimlanePanelSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(SwimlanePanelSettingRoute.name, initialChildren: children);

  static const String name = 'SwimlanePanelSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i53.SwimlanePanelSettingPage();
    },
  );
}

/// generated route for
/// [_i54.SyncSettingPage]
class SyncSettingRoute extends _i63.PageRouteInfo<void> {
  const SyncSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(SyncSettingRoute.name, initialChildren: children);

  static const String name = 'SyncSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i54.SyncSettingPage();
    },
  );
}

/// generated route for
/// [_i55.ThemeColorPage]
class ThemeColorRoute extends _i63.PageRouteInfo<void> {
  const ThemeColorRoute({List<_i63.PageRouteInfo>? children})
    : super(ThemeColorRoute.name, initialChildren: children);

  static const String name = 'ThemeColorRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i55.ThemeColorPage();
    },
  );
}

/// generated route for
/// [_i56.ToastSettingPage]
class ToastSettingRoute extends _i63.PageRouteInfo<void> {
  const ToastSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(ToastSettingRoute.name, initialChildren: children);

  static const String name = 'ToastSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i56.ToastSettingPage();
    },
  );
}

/// generated route for
/// [_i57.WebDavSyncPage]
class WebDavSyncRoute extends _i63.PageRouteInfo<void> {
  const WebDavSyncRoute({List<_i63.PageRouteInfo>? children})
    : super(WebDavSyncRoute.name, initialChildren: children);

  static const String name = 'WebDavSyncRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i57.WebDavSyncPage();
    },
  );
}

/// generated route for
/// [_i58.WebViewPage]
class WebViewRoute extends _i63.PageRouteInfo<WebViewRouteArgs> {
  WebViewRoute({
    _i66.Key? key,
    required List<String> info,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         WebViewRoute.name,
         args: WebViewRouteArgs(key: key, info: info),
         initialChildren: children,
       );

  static const String name = 'WebViewRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<WebViewRouteArgs>();
      return _i58.WebViewPage(key: args.key, info: args.info);
    },
  );
}

class WebViewRouteArgs {
  const WebViewRouteArgs({this.key, required this.info});

  final _i66.Key? key;

  final List<String> info;

  @override
  String toString() {
    return 'WebViewRouteArgs{key: $key, info: $info}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! WebViewRouteArgs) return false;
    return key == other.key &&
        const _i68.ListEquality<String>().equals(info, other.info);
  }

  @override
  int get hashCode =>
      key.hashCode ^ const _i68.ListEquality<String>().hash(info);
}

/// generated route for
/// [_i59.WorkspaceLayoutSettingPage]
class WorkspaceLayoutSettingRoute extends _i63.PageRouteInfo<void> {
  const WorkspaceLayoutSettingRoute({List<_i63.PageRouteInfo>? children})
    : super(WorkspaceLayoutSettingRoute.name, initialChildren: children);

  static const String name = 'WorkspaceLayoutSettingRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i59.WorkspaceLayoutSettingPage();
    },
  );
}

/// generated route for
/// [_i60.WorkspaceMobileCardPage]
class WorkspaceMobileCardRoute
    extends _i63.PageRouteInfo<WorkspaceMobileCardRouteArgs> {
  WorkspaceMobileCardRoute({
    _i66.Key? key,
    required String cardId,
    List<_i63.PageRouteInfo>? children,
  }) : super(
         WorkspaceMobileCardRoute.name,
         args: WorkspaceMobileCardRouteArgs(key: key, cardId: cardId),
         initialChildren: children,
       );

  static const String name = 'WorkspaceMobileCardRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      final args = data.argsAs<WorkspaceMobileCardRouteArgs>();
      return _i60.WorkspaceMobileCardPage(key: args.key, cardId: args.cardId);
    },
  );
}

class WorkspaceMobileCardRouteArgs {
  const WorkspaceMobileCardRouteArgs({this.key, required this.cardId});

  final _i66.Key? key;

  final String cardId;

  @override
  String toString() {
    return 'WorkspaceMobileCardRouteArgs{key: $key, cardId: $cardId}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! WorkspaceMobileCardRouteArgs) return false;
    return key == other.key && cardId == other.cardId;
  }

  @override
  int get hashCode => key.hashCode ^ cardId.hashCode;
}

/// generated route for
/// [_i61.WorkspaceMobileHomePage]
class WorkspaceMobileHomeRoute extends _i63.PageRouteInfo<void> {
  const WorkspaceMobileHomeRoute({List<_i63.PageRouteInfo>? children})
    : super(WorkspaceMobileHomeRoute.name, initialChildren: children);

  static const String name = 'WorkspaceMobileHomeRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i61.WorkspaceMobileHomePage();
    },
  );
}

/// generated route for
/// [_i62.WorkspaceMobileInsightsPage]
class WorkspaceMobileInsightsRoute extends _i63.PageRouteInfo<void> {
  const WorkspaceMobileInsightsRoute({List<_i63.PageRouteInfo>? children})
    : super(WorkspaceMobileInsightsRoute.name, initialChildren: children);

  static const String name = 'WorkspaceMobileInsightsRoute';

  static _i63.PageInfo page = _i63.PageInfo(
    name,
    builder: (data) {
      return const _i62.WorkspaceMobileInsightsPage();
    },
  );
}
