import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/i18n/strings.g.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/network/http/plugin/unified_comic_plugin.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/page/comic_info/method/get_plugin_detail.dart';
import 'package:zephyr/page/search_result/bloc/search_bloc.dart'
    show filterShieldedComicJsonList;
import 'package:zephyr/page/search_result/models/unified_plugin_search.dart';
import 'package:zephyr/plugin/local_comic_plugin.dart';
import 'package:zephyr/plugin/plugin_registry_service.dart';
import 'package:zephyr/util/ohos/notification.dart';
import 'package:zephyr/util/ohos/platform.dart';
import 'package:zephyr/util/platform/platform_compat.dart';
import 'package:zephyr/util/text/chinese_convert.dart';
import 'package:zephyr/widgets/comic_entry/models/models.dart';
import 'package:zephyr/widgets/toast.dart';

const int _kMaxRetryCount = 3;
const Duration _kRetryDelay = Duration(seconds: 1);
const String _kSearchSubscriptionChannelId = 'search_subscription_channel';
final _kSearchSubscriptionChannelName = t.searchSubscription.updateChannelName;
final _kSearchSubscriptionChannelDesc = t.searchSubscription.updateChannelDesc;

/// 巡检一条订阅所需的外部能力。
///
/// 抽成接口是为了让 cubit 的检测逻辑能脱离真实插件做单测：
/// 测试里换成假实现即可覆盖「插件禁用 / 空页 / 详情失败」等分支。
abstract interface class SearchSubscriptionGateway {
  /// 插件是否可用（已安装、已启用、未删除）。不可用时整条订阅跳过，不动基线。
  bool isPluginAvailable(String source);

  /// 拉第 1 页并做屏蔽词过滤，返回过滤后的列表；失败或为空返回空列表。
  Future<List<UnifiedComicListItem>> fetchFirstPage(
    SearchSubscription subscription,
  );

  /// 拉在线详情取章节数；多次重试后仍失败返回 null。
  Future<int?> fetchChapterCount(String source, String comicId);
}

/// 搜索订阅：落库走 [database] 的 `searchSubscriptions`，巡检复用插件的
/// `searchComic` + `getComicDetail`。
class SearchSubscriptionService implements SearchSubscriptionGateway {
  SearchSubscriptionService._();

  static final SearchSubscriptionService instance =
      SearchSubscriptionService._();

  /// 单测可替换的入口（默认就是应用实例）。
  static SearchSubscriptionGateway gateway = instance;

  Future<List<SearchSubscription>> listActive() =>
      database.searchSubscriptions.listActive();

  Future<SearchSubscription?> getByKey(String uniqueKey) =>
      database.searchSubscriptions.getByKey(uniqueKey);

  /// 落库：`uniqueKey` 有唯一约束，同 key 的新对象先复用已有 id。
  Future<void> putSubscription(SearchSubscription value) async {
    if (value.id == 0) {
      final existing = await getByKey(value.uniqueKey);
      if (existing != null) {
        value.id = existing.id;
      }
    }
    await database.searchSubscriptions.put(value);
  }

  @override
  bool isPluginAvailable(String source) {
    final id = source.trim();
    if (id.isEmpty || isLocalComicPluginId(id)) {
      return false;
    }
    return PluginRegistryService.I.getByUuid(id)?.isActive ?? false;
  }

  @override
  Future<List<UnifiedComicListItem>> fetchFirstPage(
    SearchSubscription subscription,
  ) async {
    final items = await _searchFirstPage(subscription);
    if (items.isEmpty) return const <UnifiedComicListItem>[];
    return _applyMaskedFilter(items);
  }

  /// 用「干净输入」直接拉第 1 页：订阅前确认「第一本」时用，口径与巡检完全一致
  /// （同样过屏蔽词、同样重试）。
  Future<List<UnifiedComicListItem>> fetchFirstPageFor({
    required String source,
    required String keyword,
    required Map<String, dynamic> extern,
  }) {
    final now = DateTime.now().toUtc();
    return fetchFirstPage(
      SearchSubscription(
        uniqueKey: '',
        source: source.trim(),
        keyword: keyword.trim(),
        extern: Map<String, dynamic>.from(extern),
        updateTime: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<int?> fetchChapterCount(String source, String comicId) async {
    final normalizedComicId = comicId.trim();
    if (normalizedComicId.isEmpty) return null;
    for (var attempt = 0; attempt < _kMaxRetryCount; attempt++) {
      try {
        final detail = await getComicDetailByPlugin(
          normalizedComicId,
          source.trim(),
        );
        return detail.normalInfo.eps.length;
      } catch (e, s) {
        logger.w(
          '搜索订阅详情失败 $source:$normalizedComicId '
          '(attempt ${attempt + 1}/$_kMaxRetryCount)',
          error: e,
          stackTrace: s,
        );
        if (attempt < _kMaxRetryCount - 1) {
          await Future<void>.delayed(_kRetryDelay);
        }
      }
    }
    return null;
  }

  /// 拉第一页：失败重试 [_kMaxRetryCount] 次，仍失败按空列表处理
  /// （调用方据此把 `lastCheckFailed` 置位并保留原基线）。
  Future<List<UnifiedComicListItem>> _searchFirstPage(
    SearchSubscription subscription,
  ) async {
    final pluginId = subscription.source.trim();
    if (pluginId.isEmpty) return const <UnifiedComicListItem>[];

    for (var attempt = 0; attempt < _kMaxRetryCount; attempt++) {
      try {
        final response = await callUnifiedComicPlugin(
          pluginId: pluginId,
          fnPath: 'searchComic',
          core: <String, dynamic>{
            'keyword': subscription.keyword,
            'page': 1,
            'isSearchAggregate': false,
          },
          extern: Map<String, dynamic>.from(subscription.extern),
        );
        final parsed = UnifiedPluginSearchResponse.fromMap(
          response.data,
          source: response.source,
        );
        final source = parsed.source.isNotEmpty ? parsed.source : pluginId;
        return parsed.items
            .map((item) => unifiedComicFromPluginSearchItem(item, source))
            .toList();
      } catch (e, s) {
        logger.w(
          '搜索订阅巡检失败 $pluginId "${subscription.keyword}" '
          '(attempt ${attempt + 1}/$_kMaxRetryCount)',
          error: e,
          stackTrace: s,
        );
        if (attempt < _kMaxRetryCount - 1) {
          await Future<void>.delayed(_kRetryDelay);
        }
      }
    }
    return const <UnifiedComicListItem>[];
  }

  /// 复用 [SearchBloc] 的屏蔽词逻辑：命中 `globalSetting.maskedKeywords` 的
  /// 条目直接从巡检视野里消失，否则被屏蔽的漫画一上榜就会被当成「更新」。
  Future<List<UnifiedComicListItem>> _applyMaskedFilter(
    List<UnifiedComicListItem> items,
  ) async {
    final maskedKeywords = _maskedKeywords();
    if (maskedKeywords.isEmpty) return items;

    // 索引随载荷带上（过滤器原样透传 entry），避免 JSON 往返重建列表项。
    final payload = <String, dynamic>{
      'comics': <Map<String, dynamic>>[
        for (var index = 0; index < items.length; index++)
          <String, dynamic>{'index': index, 'comic': items[index].toJson()},
      ],
      'maskedKeywords': maskedKeywords,
    };

    try {
      final visible = await filterShieldedComicJsonList(payload);
      final result = <UnifiedComicListItem>[];
      for (final entry in visible) {
        final index = entry['index'];
        if (index is! int || index < 0 || index >= items.length) continue;
        result.add(items[index]);
      }
      return result;
    } catch (e, s) {
      logger.w('搜索订阅屏蔽词过滤失败，退回未过滤结果', error: e, stackTrace: s);
      return items;
    }
  }

  List<String> _maskedKeywords() {
    final keywords = <String>{};
    for (final keyword in globalSetting.maskedKeywords) {
      final text = _normalizeMaskedText(keyword.trim());
      if (text.isNotEmpty) keywords.add(text);
    }
    final sorted = keywords.toList()..sort();
    return sorted;
  }

  String _normalizeMaskedText(String text) {
    final lower = text.toLowerCase();
    try {
      return t2s(lower);
    } catch (_) {
      return lower;
    }
  }

  /// 发送更新通知与应用内提示。
  Future<void> notifyUpdate(int updateCount) async {
    final title = t.searchSubscription.updateTitle;
    final body = updateCount == 1
        ? t.searchSubscription.updatedSingle
        : t.searchSubscription.updatedMultiple(count: updateCount);

    // 浏览器没有本地通知插件实现，巡检结果只走下面的应用内 toast。
    if (!isWeb) {
      try {
        final id = DateTime.now().millisecondsSinceEpoch % 2147483647;
        if (isOhos) {
          await publishOhosNotification(id: id, title: title, body: body);
        } else {
          await flutterLocalNotificationsPlugin.show(
            id: id,
            title: title,
            body: body,
            notificationDetails: _notificationDetails(),
          );
        }
      } catch (e, s) {
        logger.e('搜索订阅通知发送失败', error: e, stackTrace: s);
      }
    }

    try {
      eventBus.fire(
        ToastEvent(
          type: ToastType.info,
          title: title,
          message: body,
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e, s) {
      logger.e('搜索订阅 Toast 发送失败', error: e, stackTrace: s);
    }
  }

  NotificationDetails _notificationDetails() {
    final androidDetails = AndroidNotificationDetails(
      _kSearchSubscriptionChannelId,
      _kSearchSubscriptionChannelName,
      channelDescription: _kSearchSubscriptionChannelDesc,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    );
    const darwinDetails = DarwinNotificationDetails();
    final linuxDetails = LinuxNotificationDetails(
      urgency: LinuxNotificationUrgency.normal,
    );
    const windowsDetails = WindowsNotificationDetails();
    return NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
      linux: linuxDetails,
      windows: windowsDetails,
    );
  }
}
