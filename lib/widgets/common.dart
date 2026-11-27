import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../game/game_state.dart';

class GameColors {
  static const bg1 = Color(0xFFFFF4E4); // 奶油色
  static const bg2 = Color(0xFFFFDDEA); // 樱花粉
  static const ink = Color(0xFF4A3428); // 主文字：深棕
  static const inkSoft = Color(0xFF8E7468); // 次要文字
  static const primary = Color(0xFFFF7FA8); // 主按钮：粉
  static const gold = Color(0xFFF5A623);
  static const gem = Color(0xFF4FA3F7);
  static const food = Color(0xFFFF8A4C);
  static const full = Color(0xFFFF6B8B);
  static const panel = Color(0xD9FFFFFF);
  static const red = Color(0xFFFF4D5E);

  static Color of(PushKind k) => switch (k) {
        PushKind.notification => const Color(0xFF3D8BFF),
        PushKind.custom => const Color(0xFF22C55E),
        PushKind.inApp => const Color(0xFFF59E0B),
      };
}

/// 奶油到樱花粉的渐变背景，点缀淡淡的小爪印。
class GameBackground extends StatelessWidget {
  const GameBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [GameColors.bg1, GameColors.bg2],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, box) => Stack(
        children: [
          for (var i = 0; i < 14; i++)
            Positioned(
              left: (i * 97 % 100) / 100 * box.maxWidth,
              top: (i * 211 % 100) / 100 * box.maxHeight,
              child: Transform.rotate(
                angle: (i % 5 - 2) * 0.35,
                child: Text('🐾',
                    style: TextStyle(
                        fontSize: 18.0 + (i % 3) * 6,
                        color: Colors.black.withValues(alpha: 0.06))),
              ),
            ),
          Positioned.fill(child: child),
        ],
        ),
      ),
    );
  }
}

/// 白色圆角卡片。
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding, this.color});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color ?? GameColors.panel,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
              color: Color(0x14FF7FA8), blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: child,
    );
  }
}

/// 顶部资源栏：金币 / 钻石 / 猫粮。金币变化时播放飘字。
///
/// 只播放“本资源栏出现之后”发生的金币变化：每个页面都有自己的资源栏，
/// 如果不记下进入页面时的 tick，打开邮箱等新页面时会把上一次的 “+500” 重播一遍。
class ResourceBar extends StatefulWidget {
  const ResourceBar({super.key});

  @override
  State<ResourceBar> createState() => _ResourceBarState();
}

class _ResourceBarState extends State<ResourceBar> {
  final g = GameState.instance;
  late final int _tickAtMount;

  @override
  void initState() {
    super.initState();
    // 记下进入页面时的 tick。例外：1.5 秒内刚发生的变化仍然要播——
    // 点击通知时是“先跳到活动页、同时发 reward_coins”，奖励比新页面早一步到。
    final fresh = DateTime.now().difference(g.lastCoinAt) <
        const Duration(milliseconds: 1500);
    _tickAtMount = fresh ? g.coinAnimTick - 1 : g.coinAnimTick;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: g,
      builder: (context, _) => Row(
        children: [
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                _Chip(icon: '🪙', value: '${g.coins}', color: GameColors.gold),
                if (g.lastCoinDelta != 0 && g.coinAnimTick > _tickAtMount)
                  Positioned(
                    left: 40,
                    top: -4,
                    child: _FloatText(
                      key: ValueKey(g.coinAnimTick),
                      text:
                          '${g.lastCoinDelta > 0 ? '+' : ''}${g.lastCoinDelta}',
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
              child: _Chip(icon: '💎', value: '${g.gems}', color: GameColors.gem)),
          const SizedBox(width: 8),
          Expanded(
              child:
                  _Chip(icon: '🐟', value: '${g.food}', color: GameColors.food)),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.value, required this.color});
  final String icon;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Row(
        children: [
          Text(icon, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(value,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w800, fontSize: 14)),
          ),
        ],
      ),
    );
  }
}

class _FloatText extends StatelessWidget {
  const _FloatText({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1400),
      builder: (context, t, child) => Opacity(
        opacity: (1 - t).clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, 20 - 40 * t),
          child: Transform.scale(scale: 1 + 0.4 * (1 - t), child: child),
        ),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: GameColors.gold,
          fontSize: 22,
          fontWeight: FontWeight.w900,
          shadows: [Shadow(color: Colors.white, blurRadius: 6)],
        ),
      ),
    );
  }
}

/// 进度条（饱食度等）。
class StatBar extends StatelessWidget {
  const StatBar(
      {super.key,
      required this.icon,
      required this.label,
      required this.value,
      required this.max,
      required this.color});
  final String icon;
  final String label;
  final int value;
  final int max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(icon, style: const TextStyle(fontSize: 18)),
        const SizedBox(width: 6),
        Text(label,
            style: const TextStyle(
                color: GameColors.ink, fontWeight: FontWeight.w700)),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: value / max),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v.clamp(0, 1),
                minHeight: 12,
                color: color,
                backgroundColor: color.withValues(alpha: 0.15),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text('$value/$max',
            style: TextStyle(color: color, fontWeight: FontWeight.w800)),
      ],
    );
  }
}

/// 红点。
class RedDot extends StatelessWidget {
  const RedDot({super.key, required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
          color: GameColors.red, borderRadius: BorderRadius.circular(10)),
      child: Text('$count',
          style: const TextStyle(
              color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }
}

/// 页面通用骨架：背景 + 返回按钮 + 标题 + 资源栏。
class GamePage extends StatelessWidget {
  const GamePage({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_ios_new,
                          color: GameColors.ink),
                    ),
                    Text(title,
                        style: const TextStyle(
                            color: GameColors.ink,
                            fontSize: 20,
                            fontWeight: FontWeight.w900)),
                  ],
                ),
                const SizedBox(height: 6),
                const ResourceBar(),
                const SizedBox(height: 14),
                Expanded(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 演示标签：收到任何一种消息时，在屏幕底部弹出彩色胶囊，标明消息类型。
/// 录视频时打开，让观众一眼分清三种消息。可在“调试”页关闭。
class DemoLabelOverlay extends StatefulWidget {
  const DemoLabelOverlay({super.key, required this.child});
  final Widget child;

  @override
  State<DemoLabelOverlay> createState() => _DemoLabelOverlayState();
}

class _DemoLabelOverlayState extends State<DemoLabelOverlay> {
  final g = GameState.instance;
  DemoEvent? _visible;
  int? _lastId;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    g.addListener(_onChange);
  }

  void _onChange() {
    final e = g.lastDemoEvent;
    if (e == null || e.id == _lastId) return;
    _lastId = e.id;
    _timer?.cancel();
    setState(() => _visible = e);
    _timer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _visible = null);
    });
  }

  @override
  void dispose() {
    g.removeListener(_onChange);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = _visible;
    return Stack(
      children: [
        widget.child,
        Positioned(
          left: 16,
          right: 16,
          bottom: MediaQuery.of(context).padding.bottom + 24,
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (c, a) => SlideTransition(
                position: Tween(begin: const Offset(0, 0.6), end: Offset.zero)
                    .animate(a),
                child: FadeTransition(opacity: a, child: c),
              ),
              child: (e == null || !g.showDemoLabels)
                  ? const SizedBox.shrink()
                  : _DemoCapsule(key: ValueKey(e.id), event: e),
            ),
          ),
        ),
      ],
    );
  }
}

class _DemoCapsule extends StatelessWidget {
  const _DemoCapsule({super.key, required this.event});
  final DemoEvent event;

  @override
  Widget build(BuildContext context) {
    final c = GameColors.of(event.kind);
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: c.withValues(alpha: 0.5), blurRadius: 16)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('📩 ${event.kind.label}',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 2),
            Text(event.kind.hint,
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
            if (event.detail.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(event.detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
            ],
          ],
        ),
      ),
    );
  }
}

/// 圆润的游戏风按钮。
class GameButton extends StatelessWidget {
  const GameButton(
      {super.key,
      required this.label,
      required this.onTap,
      this.color = GameColors.primary,
      this.textColor = Colors.white});
  final String label;
  final VoidCallback? onTap;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(18),
      elevation: onTap == null ? 0 : 2,
      shadowColor: color,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: textColor, fontWeight: FontWeight.w900, fontSize: 15)),
        ),
      ),
    );
  }
}

/// 宠物形象：表情随饱食度变化；VIP 戴皇冠；可以有装扮。
/// [bounceKey] 变化时跳一下并冒出爱心（喂食反馈）。
class PetAvatar extends StatelessWidget {
  const PetAvatar({super.key, this.size = 150, this.bounceKey = 0});
  final double size;
  final int bounceKey;

  @override
  Widget build(BuildContext context) {
    final g = GameState.instance;
    return SizedBox(
      width: size * 1.4,
      height: size * 1.4,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size * 1.15,
            height: size * 1.15,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.7),
              boxShadow: const [
                BoxShadow(color: Color(0x33FF7FA8), blurRadius: 30)
              ],
            ),
          ),
          TweenAnimationBuilder<double>(
            key: ValueKey(bounceKey),
            tween: Tween(begin: bounceKey == 0 ? 1 : 0, end: 1),
            duration: const Duration(milliseconds: 600),
            builder: (context, t, child) {
              // 0 → 1：先压扁再弹起
              final s = 1 + 0.18 * (1 - t) * (t < 0.3 ? -1 : 1);
              return Transform.translate(
                offset: Offset(0, -24 * (1 - (2 * t - 1).abs())),
                child: Transform.scale(scale: s, child: child),
              );
            },
            child: Text(g.petEmoji, style: TextStyle(fontSize: size * 0.75)),
          ),
          if (g.vip)
            Positioned(
              top: size * 0.02,
              child: Text('👑', style: TextStyle(fontSize: size * 0.28)),
            ),
          if (g.costume != null)
            Positioned(
              right: size * 0.18,
              bottom: size * 0.2,
              child: Text(g.costume!, style: TextStyle(fontSize: size * 0.3)),
            ),
          if (bounceKey > 0) _Hearts(key: ValueKey('h$bounceKey'), size: size),
        ],
      ),
    );
  }
}

class _Hearts extends StatelessWidget {
  const _Hearts({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1200),
        builder: (context, t, _) => Opacity(
          opacity: (1 - t).clamp(0, 1),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (final (dx, delay) in const [(-0.45, 0.0), (0.0, 0.1), (0.42, 0.2)])
                Transform.translate(
                  offset: Offset(
                      dx * size, -size * 0.2 - size * 0.5 * (t - delay).clamp(0, 1)),
                  child: Text('♥',
                      style: TextStyle(
                          fontSize: size * 0.22,
                          color: GameColors.full,
                          fontWeight: FontWeight.w900)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
