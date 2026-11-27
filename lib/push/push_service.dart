import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_plugin_engagelab/flutter_plugin_engagelab.dart';

import '../game/game_state.dart';

/// 全局导航 key，用于点击通知后跳转页面（包括冷启动）。
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// EngageLab AppPush 接入封装。
///
/// 三种消息在 App 里的处理方式：
/// - 通知消息：系统负责展示；App 只处理“点击” → 读取 extras.page 跳转。
/// - 自定义消息：系统不展示；App 解析 content(JSON) → 改金币 / 红点 / 活动开关。
/// - 应用内消息：SDK 自己渲染弹窗；App 只收到展示 / 点击回调（用于统计或跳转）。
class PushService {
  PushService._();

  /// iOS 才需要在代码里传 AppKey；Android 的 AppKey 写在 build.gradle 的 manifestPlaceholders 里。
  static const String iosAppKey = 'YOUR_ENGAGELAB_APPKEY';
  static const String channel = 'developer';

  static final GameState _game = GameState.instance;
  static String? _pendingRoute;

  static void init() {
    if (kIsWeb) return; // 仅用于浏览器里预览 UI，推送不支持 Web
    // 必须先注册回调再初始化。冷启动时 Android 插件会缓存事件，注册后补发。
    FlutterPluginEngagelab.addEventHandler(onMTCommonReceiver: _onEvent);
    FlutterPluginEngagelab.configDebugMode(true);

    if (Platform.isIOS) {
      FlutterPluginEngagelab.initIos(appKey: iosAppKey, channel: channel);
      FlutterPluginEngagelab.checkNotificationAuthorizationIos();
    } else if (Platform.isAndroid) {
      FlutterPluginEngagelab.initAndroid();
    }
    _refreshRegistrationId();
  }

  static bool _synced = false;

  /// 连上长连接后读一次服务端的标签和别名（App 重启后本地状态是空的）。
  static void _syncTagsAndAlias() {
    if (_synced || kIsWeb) return;
    _synced = true;
    FlutterPluginEngagelab.queryAllTag(_seq++);
    FlutterPluginEngagelab.getAlias(_seq++);
  }

  static Future<void> _refreshRegistrationId() async {
    try {
      final rid = await FlutterPluginEngagelab.getRegistrationId();
      if (rid.isNotEmpty) {
        _game.update(() => _game.registrationId = rid);
      }
    } catch (e) {
      _game.log('获取 RegistrationID 失败: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // 事件分发
  // ---------------------------------------------------------------------------

  static Future<void> _onEvent(Map<String, dynamic> message) async {
    final String name = '${message['event_name']}';
    final Map<String, dynamic> data = _asMap(message['event_data']);
    _game.log('$name ${message['event_data']}');

    switch (name) {
      case 'onConnectStatus':
      case 'networkDidLogin':
        _game.update(() => _game.connectStatus =
            (data['enable'] == false) ? '未连接' : '已连接');
        _refreshRegistrationId();
        if (data['enable'] != false) _syncTagsAndAlias();
        break;

      case 'onPlatformToken':
        // platform: 1 小米 2 华为 3 魅族 4 OPPO 5 vivo 8 Google(FCM)
        final p = data['platform'];
        _game.log('厂商通道注册成功 platform=$p ${p == 8 ? "(FCM ✅)" : ""}');
        break;

      case 'onNotificationArrived':
        // App 在前台时收到通知（iOS 仅前台回调）。
        _game.showDemo(PushKind.notification, '${data['title'] ?? ''}');
        break;

      case 'onNotificationClicked':
        _game.showDemo(PushKind.notification, '点击：${data['title'] ?? ''}');
        _openDeeplinkFromClick(data['intentUri']?.toString());
        final extras = _asMap(data['extras']);
        _game.update(() {
          _game.lastPushExtras = extras;
          _game.lastPushExtrasAt = DateTime.now();
        });
        _openPage(extras['page']?.toString());
        _applyRewardFromExtras(extras);
        break;

      case 'onCustomMessage':
        _handleCustomMessage(data);
        break;

      case 'onInAppMessageShow':
        _game.showDemo(PushKind.inApp, '弹窗已展示');
        break;

      case 'onInAppMessageClick':
        final extras = _asMap(data['extras']);
        final mailed = _mailFromExtras(extras) || _giftJustMailed();
        _game.showDemo(
            PushKind.inApp, mailed ? '用户点击了弹窗 · 奖励已放进邮箱' : '用户点击了弹窗');
        _openPage(extras['page']?.toString());
        _applyRewardFromExtras(extras);
        break;

      case 'onTagMessage':
        _game.log('标签操作结果 code=${data['code']} tags=${data['tags']}');
        // 设置 / 查询成功都会带回完整标签列表：以服务端为准同步到本地
        // （App 重启后本地是空的，启动时 queryAllTag 读回来）。
        final t = data['tags'];
        if ('${data['code']}' == '0' && t is List) {
          _game.update(() => _game.tags
            ..clear()
            ..addAll(t.map((e) => '$e')));
        }
        break;

      case 'onAliasMessage':
        _game.log('别名操作结果 code=${data['code']} alias=${data['alias']}');
        final al = data['alias'];
        if ('${data['code']}' == '0' && al is String) {
          _game.update(() => _game.alias = al);
        }
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // 自定义消息协议（控制台“自定义消息”的内容填 JSON）
  //
  //   {"action":"add_coins","amount":500}
  //   {"action":"add_gems","amount":10}
  //   {"action":"add_food","amount":10}               // 猫粮 +10
  //   {"action":"feed_full"}                          // 直接喂饱（不带 amount = 加满）
  //   {"action":"new_mail","title":"好友赠送","from":"Luna","reward":200}  // 可加 "costume":"🧣"
  //   {"action":"live_event","name":"双倍金币 · 30 分钟"}  // name 为空字符串 = 关闭活动
  //   {"action":"set_vip","value":true}               // 宠物戴小皇冠
  //   {"action":"set_costume","value":"🧣"}           // 获得并换上装扮，value 为空 = 脱掉
  //   {"action":"add_costume","value":"🎅"}           // 只放进衣柜，不自动换上
  //   {"action":"contest_settle"}                     // 选美大赛结束，按名次发奖励邮件
  //   [ {...}, {...} ]                                // 数组 = 一次执行多个动作
  //
  // 也兼容方案文档里的简写：{"type":"coin","amount":500}、{"type":"mail",...}
  // （type 取值见 _typeAlias）。
  // 也可以把这些字段放在“附加字段(extras)”里，content 留空或随便写。
  // ---------------------------------------------------------------------------

  static const Map<String, String> _typeAlias = {
    'coin': 'add_coins',
    'gem': 'add_gems',
    'food': 'add_food',
    'full': 'feed_full',
    'mail': 'new_mail',
    'event': 'live_event',
    'vip': 'set_vip',
    'costume': 'set_costume',
  };

  static void _handleCustomMessage(Map<String, dynamic> data) {
    final content = data['content'];
    dynamic payload;
    if (content is String && content.trim().isNotEmpty) {
      final text = content.trim();
      try {
        payload = jsonDecode(text);
      } catch (_) {
        // 实测：控制台发 [{...},{...}] 时，到达手机的 content 外层 [] 被去掉了，
        // 变成 {...},{...}（不是合法 JSON）。补回 [] 再解析一次。
        try {
          payload = jsonDecode('[$text]');
        } catch (_) {
          payload = null;
        }
      }
    }
    payload ??= _asMap(data['extras']);

    final actions = payload is List ? payload : [payload];
    final done = <String>[];
    for (final a in actions) {
      final desc = _runAction(_asMap(a));
      if (desc != null) done.add(desc);
    }
    _game.showDemo(
        PushKind.custom, done.isEmpty ? '收到数据：$content' : done.join('，'));
  }

  static String? _runAction(Map<String, dynamic> a) {
    int intOf(String k, [int d = 0]) => int.tryParse('${a[k] ?? d}') ?? d;
    final action = a['action'] ?? _typeAlias['${a['type']}'];
    switch (action) {
      case 'add_coins':
        final n = intOf('amount', 100);
        _game.addCoins(n);
        return '金币 +$n';
      case 'add_gems':
        final n = intOf('amount', 10);
        _game.addGems(n);
        return '钻石 +$n';
      case 'add_food':
        final n = intOf('amount', 10);
        _game.addFood(n);
        return '猫粮 +$n';
      case 'feed_full':
      case 'refill_energy': // 旧名字，保留兼容
        a['amount'] == null
            ? _game.fillFullness()
            : _game.fillFullness(intOf('amount'));
        return '${_game.petName}吃饱了';
      case 'new_mail':
        _game.addMail(MailItem(
          title: '${a['title'] ?? '新邮件'}',
          from: '${a['from'] ?? '系统'}',
          reward: intOf('reward'),
          costume: (a['costume'] == null || '${a['costume']}'.isEmpty)
              ? null
              : '${a['costume']}',
        ));
        return '新邮件 +1';
      case 'live_event':
        final name = '${a['name'] ?? ''}';
        _game.setLiveEvent(name.isEmpty ? null : name);
        return name.isEmpty ? '活动已关闭' : '活动上线：$name';
      case 'set_vip':
        final v = a['value'] == true || '${a['value']}' == 'true';
        _game.setVip(v);
        return v ? '已开通 VIP（戴上小皇冠）' : '已取消 VIP';
      case 'set_costume':
        final c = '${a['value'] ?? ''}';
        _game.setCostume(c);
        return c.isEmpty ? '装扮已脱下' : '换上装扮 $c';
      case 'contest_settle':
        return _game.settleContest() ?? '选美大赛：没报名或已经结算过';
      case 'add_costume':
        final c = '${a['value'] ?? ''}'.trim();
        if (c.isEmpty) return null;
        _game.unlockCostume(c);
        return '获得装扮 $c（已放进衣柜）';
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // HTML 应用内消息（开宝箱）的奖励：放在 Deeplink 参数里。
  //
  // 实测：① 控制台发 HTML 应用内消息时 extras 是 null；② onInAppMessageShow 给的
  // HTML 文件路径，App 去读时 SDK 已经删掉了。唯一可靠送到 App 的是按钮打开的 Deeplink：
  //   gamedemo://app/mail?gift=圣诞宝箱奖励|500|🧣     （去邮箱领取）
  //   gamedemo://app/event?gift=圣诞宝箱奖励|500|🧣    （稍后再领 → 活动页）
  // gift 格式：邮件标题|金币|装扮。main.dart 的 onGenerateRoute 解析后调用这里。
  // ---------------------------------------------------------------------------

  static DateTime _lastGiftAt = DateTime.fromMillisecondsSinceEpoch(0);

  static void handleLinkParams(Map<String, String> params) {
    final gift = params['gift'];
    if (gift == null || gift.trim().isEmpty) return;
    final parts = gift.split('|');
    final title = parts[0].trim();
    if (title.isEmpty) return;
    final costume = parts.length > 2 ? parts[2].trim() : '';
    _game.addMail(MailItem(
      title: title,
      from: '圣诞活动',
      reward: parts.length > 1 ? int.tryParse(parts[1].trim()) ?? 0 : 0,
      costume: costume.isEmpty ? null : costume,
    ));
    _lastGiftAt = DateTime.now();
    _game.log('Deeplink 带奖励邮件：$title');
    // Deeplink 和点击回调谁先到不一定；如果点击胶囊已经弹过了，补一条说明。
    _game.showDemo(PushKind.inApp, '用户点击了弹窗 · 奖励已放进邮箱');
  }

  /// 点击回调到达时，奖励邮件是不是刚由 Deeplink 发出（2 秒内）。
  static bool _giftJustMailed() =>
      DateTime.now().difference(_lastGiftAt) < const Duration(seconds: 2);

  /// 应用内消息（开宝箱）点击后把奖励作为邮件发到邮箱，由用户自己去领取。
  /// 控制台“附加参数”：mail_title（必填，有它才发邮件）、mail_from、mail_reward、mail_costume。
  static bool _mailFromExtras(Map<String, dynamic> extras) {
    final title = '${extras['mail_title'] ?? ''}'.trim();
    if (title.isEmpty) return false;
    final from = '${extras['mail_from'] ?? ''}'.trim();
    final costume = '${extras['mail_costume'] ?? ''}'.trim();
    _game.addMail(MailItem(
      title: title,
      from: from.isEmpty ? '圣诞活动' : from,
      reward: int.tryParse('${extras['mail_reward'] ?? ''}') ?? 0,
      costume: costume.isEmpty ? null : costume,
    ));
    return true;
  }

  /// 通知 / 应用内消息的 extras 里可带 reward_coins，点击后发奖励（演示“召回奖励”）。
  static void _applyRewardFromExtras(Map<String, dynamic> extras) {
    final n = int.tryParse('${extras['reward_coins'] ?? ''}');
    if (n != null && n > 0) _game.addCoins(n);
  }

  // ---------------------------------------------------------------------------
  // 页面跳转：extras.page = home / mail / event / shop
  // ---------------------------------------------------------------------------

  static const Set<String> _pages = {'mail', 'event', 'shop'};

  static void _openPage(String? page) {
    if (page == null || !_pages.contains(page)) return;
    final route = '/$page';
    final nav = navigatorKey.currentState;
    if (nav == null) {
      _pendingRoute = route; // 冷启动：首页渲染完后再跳
      return;
    }
    nav.pushNamedAndRemoveUntil(route, (r) => r.isFirst);
  }

  /// 在首页首帧后调用，处理冷启动时点击通知带来的跳转。
  static void flushPendingRoute() {
    final r = _pendingRoute;
    if (r == null) return;
    _pendingRoute = null;
    navigatorKey.currentState?.pushNamed(r);
  }

  // ---------------------------------------------------------------------------
  // 标签：用于控制台按“用户分群”推送（演示精准触达）
  // ---------------------------------------------------------------------------

  static int _seq = 1;

  static void setTags(Set<String> tags) {
    _game.update(() {
      _game.tags
        ..clear()
        ..addAll(tags);
    });
    if (kIsWeb) return;
    if (tags.isEmpty) {
      FlutterPluginEngagelab.deleteAllTag(_seq++);
    } else {
      FlutterPluginEngagelab.updateTags(
          {'sequence': _seq++, 'tags': tags.toList()});
    }
  }

  /// 别名：一个用户一个，用于“单独推送”（订单成功、活动报名成功）。空字符串 = 清除。
  static void setAlias(String alias) {
    _game.update(() => _game.alias = alias);
    if (kIsWeb) return;
    if (alias.isEmpty) {
      FlutterPluginEngagelab.clearAlias(_seq++);
    } else {
      FlutterPluginEngagelab.setAlias(_seq++, alias);
    }
  }

  /// Deeplink / 路由跳转记一笔，方便在调试页确认点击通知后走了哪个路由。
  static void logRoute(String name) {
    if (name != '/') _game.log('打开路由 $name');
    _lastRoute = name;
    _lastRouteAt = DateTime.now();
  }

  static String? _lastRoute;
  static DateTime _lastRouteAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// 点击通知时 SDK 回调里带的 Deeplink（intentUri）。
  ///
  /// 正常情况下系统已经按 Deeplink 打开了页面；但 App 刚被 FCM 在后台唤醒、
  /// 界面还没起来时，系统那次跳转会在 Flutter 启动过程中丢掉，只停在首页（实测）。
  /// 所以这里再补跳一次；如果系统那次已经跳到同一路由（几秒内），就不重复跳。
  static void _openDeeplinkFromClick(String? uri) {
    final route = deeplinkToRoute(uri);
    if (route == null) return;
    Future.delayed(const Duration(milliseconds: 1500), () {
      final recent = DateTime.now().difference(_lastRouteAt).inSeconds < 6;
      if (recent && _lastRoute == route) return;
      _game.log('点击通知补跳 $route');
      final nav = navigatorKey.currentState;
      if (nav == null) {
        _pendingRoute = route;
        return;
      }
      nav.pushNamedAndRemoveUntil(route, (r) => r.isFirst);
    });
  }

  /// petgame://order/detail?id=1 → /order/detail?id=1；gamedemo://app/shop → /shop。
  static String? deeplinkToRoute(String? uri) {
    if (uri == null || uri.isEmpty) return null;
    final m = RegExp(r'^(petgame|gamedemo)://([^/?#]*)([^#]*)').firstMatch(uri);
    if (m == null) return null;
    final host = m.group(2)!;
    final rest = m.group(3)!; // /path?query
    if (host.isEmpty || host == 'app') return rest.isEmpty ? '/' : rest;
    return '/$host$rest';
  }

  // iOS 应用内消息需要告知当前页面；Android 上插件内部直接忽略。
  static void pageEnter(String name) {
    if (!kIsWeb) FlutterPluginEngagelab.pageEnterTo(name);
  }

  static void pageLeave(String name) {
    if (!kIsWeb) FlutterPluginEngagelab.pageLeave(name);
  }

  static Map<String, dynamic> _asMap(dynamic v) {
    if (v is Map) return v.map((k, val) => MapEntry('$k', val));
    if (v is String && v.trim().startsWith('{')) {
      try {
        final d = jsonDecode(v);
        if (d is Map) return d.map((k, val) => MapEntry('$k', val));
      } catch (_) {}
    }
    return <String, dynamic>{};
  }
}
