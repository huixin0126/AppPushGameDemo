import 'package:material_ui/material_ui.dart';

import 'pages/debug_page.dart';
import 'pages/detail_pages.dart';
import 'pages/event_page.dart';
import 'pages/home_page.dart';
import 'pages/mail_page.dart';
import 'pages/order_pages.dart';
import 'pages/shop_page.dart';
import 'pages/wardrobe_page.dart';
import 'push/push_service.dart';
import 'widgets/common.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  PushService.init();
  runApp(const GameDemoApp());
}

class GameDemoApp extends StatelessWidget {
  const GameDemoApp({super.key});

  // 路由名 = 通知 extras.page = Deeplink 路径（gamedemo://app/shop → /shop）
  static final Map<String, WidgetBuilder> _routes = {
    '/': (_) => const HomePage(),
    '/mail': (_) => const MailPage(),
    '/event': (_) => const EventPage(),
    '/shop': (_) => const ShopPage(),
    '/debug': (_) => const DebugPage(),
    '/wardrobe': (_) => const WardrobePage(),
    // 运营推送落地页（带 id，见 detail_pages.dart）
    '/order/list': (_) => const OrderListPage(),
    '/order/detail': (_) => const OrderDetailPage(),
    '/activity/detail': (_) => const ActivityDetailPage(),
    '/notice/detail': (_) => const NoticePage(),
  };

  /// 带参数的 Deeplink：
  ///   petgame://order/detail?id=ORD20261126001   → /order/detail，arguments = {id: ...}
  ///   gamedemo://app/mail?gift=圣诞宝箱奖励|500|🧣  → /mail（gift 参数交给 PushService 发奖励邮件）
  /// Flutter 把 "/order/detail?id=..." 整个当路由名推进来，routes 里没有，就走到这里。
  /// 不认识的路径回到首页，避免报错。
  static Route<dynamic> _onGenerateRoute(RouteSettings settings) {
    // 手动拆：gift 参数里有 | 和 emoji，不一定是合法 URI，Uri.parse 可能失败。
    final name = settings.name ?? '/';
    final q = name.indexOf('?');
    final path = q < 0 ? name : name.substring(0, q);
    final params = <String, String>{};
    if (q >= 0) {
      for (final kv in name.substring(q + 1).split('&')) {
        final i = kv.indexOf('=');
        if (i <= 0) continue;
        var v = kv.substring(i + 1);
        try {
          v = Uri.decodeQueryComponent(v);
        } catch (_) {}
        params[kv.substring(0, i)] = v;
      }
    }
    if (params.containsKey('gift')) PushService.handleLinkParams(params);
    final known = _routes.containsKey(path);
    PushService.logRoute(settings.name ?? '/');
    return MaterialPageRoute(
        settings: RouteSettings(
            name: known ? path : '/',
            arguments: params.isEmpty ? settings.arguments : params),
        builder: _routes[known ? path : '/']!);
  }

  /// 冷启动带 Deeplink 时，默认会按 "/"、"/order"、"/order/detail" 逐级压栈；
  /// 这里改成只压“首页 + 目标页”，返回键能回到首页。
  static List<Route<dynamic>> _onGenerateInitialRoutes(String name) {
    final home = _onGenerateRoute(const RouteSettings(name: '/'));
    if (name == '/' || name.isEmpty) return [home];
    return [home, _onGenerateRoute(RouteSettings(name: name))];
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '喵喵小屋',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      navigatorObservers: [_PageTracker()],
      theme: ThemeData(
        brightness: Brightness.light,
        colorSchemeSeed: const Color(0xFFFF7FA8),
        useMaterial3: true,
      ),
      initialRoute: '/',
      routes: _routes,
      onGenerateRoute: _onGenerateRoute,
      onGenerateInitialRoutes: _onGenerateInitialRoutes,
      builder: (context, child) => DemoLabelOverlay(child: child!),
    );
  }
}

/// iOS 的应用内消息需要知道当前页面（控制台“指定页面路径”填这里的名字：home / mail / event / shop）。
class _PageTracker extends NavigatorObserver {
  String _name(Route<dynamic>? r) {
    final n = r?.settings.name;
    if (n == null) return '';
    return n == '/' ? 'home' : n.substring(1);
  }

  void _enter(Route<dynamic>? r) {
    final n = _name(r);
    if (n.isNotEmpty) PushService.pageEnter(n);
  }

  void _leave(Route<dynamic>? r) {
    final n = _name(r);
    if (n.isNotEmpty) PushService.pageLeave(n);
  }

  @override
  void didPush(Route route, Route? previousRoute) {
    _leave(previousRoute);
    _enter(route);
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    _leave(route);
    _enter(previousRoute);
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    _leave(oldRoute);
    _enter(newRoute);
  }
}
