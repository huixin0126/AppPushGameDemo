import 'package:material_ui/material_ui.dart';

import '../game/catalog.dart';
import '../game/game_state.dart';
import '../push/push_service.dart';
import '../widgets/common.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final g = GameState.instance;

  @override
  void initState() {
    super.initState();
    // 冷启动点击通知 → 首页渲染后再跳到目标页
    WidgetsBinding.instance
        .addPostFrameCallback((_) => PushService.flushPendingRoute());
  }

  void _feed() {
    if (!g.feed()) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('猫粮吃完啦！去商城买一点吧 🐟')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: g,
            builder: (context, _) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                children: [
                  _header(),
                  const SizedBox(height: 12),
                  const ResourceBar(),
                  const SizedBox(height: 12),
                  if (g.liveEventName != null) _liveEventBanner(),
                  Expanded(child: _petArea()),
                  Align(
                    alignment: Alignment.centerRight,
                    child: _wardrobeButton(),
                  ),
                  const SizedBox(height: 8),
                  Panel(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    child: StatBar(
                      icon: '🍖',
                      label: '饱食度',
                      value: g.fullness,
                      max: g.maxFullness,
                      color: GameColors.full,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: GameButton(
                      label: g.liveEventName != null
                          ? '🐟  喂食（-1🐟  +${g.feedReward}🪙 双倍中）'
                          : '🐟  喂食（-1🐟  +${g.feedReward}🪙）',
                      onTap: _feed,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _bottomNav(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(
                color: g.vip ? GameColors.gold : GameColors.primary, width: 2),
          ),
          child: const Text('🐱', style: TextStyle(fontSize: 24)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Text(g.petName,
                    style: const TextStyle(
                        color: GameColors.ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 17)),
                if (g.vip) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                        color: GameColors.gold,
                        borderRadius: BorderRadius.circular(6)),
                    child: const Text('VIP',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900)),
                  ),
                ],
              ]),
              Text('Lv.${g.level}  ·  喵喵小屋',
                  style:
                      const TextStyle(color: GameColors.inkSoft, fontSize: 12)),
            ],
          ),
        ),
        IconButton(
          tooltip: '调试 / 设备信息',
          onPressed: () => Navigator.pushNamed(context, '/debug'),
          icon: const Icon(Icons.settings, color: GameColors.inkSoft),
        ),
      ],
    );
  }

  Widget _liveEventBanner() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.pushNamed(context, '/event'),
        child: Panel(
          color: const Color(0xFFFF7FA8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              const Text('🎉', style: TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Text('限时活动：${g.liveEventName}',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w800)),
              ),
              const Icon(Icons.chevron_right, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }

  Widget _petArea() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: _feed,
          child: PetAvatar(size: 150, bounceKey: g.feedTick),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text('${g.petName}：${g.mood}',
              style: const TextStyle(
                  color: GameColors.ink, fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }

  /// 衣柜入口：放在饱食度上方右侧，跟宠物放在一起（换装是对宠物的操作）。
  Widget _wardrobeButton() {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () => Navigator.pushNamed(context, '/wardrobe'),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(g.costume ?? '👗', style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 6),
              const Text('装扮',
                  style: TextStyle(
                      color: GameColors.ink, fontWeight: FontWeight.w800)),
            ]),
          ),
          Positioned(
              right: -2, top: -4, child: RedDot(count: g.newCostumes.length)),
        ],
      ),
    );
  }

  Widget _bottomNav() {
    Widget item(String icon, String label, String route, {int badge = 0}) {
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.pushNamed(context, route),
          child: Panel(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Column(children: [
                  Text(icon, style: const TextStyle(fontSize: 26)),
                  const SizedBox(height: 4),
                  Text(label,
                      style: const TextStyle(
                          color: GameColors.ink, fontWeight: FontWeight.w700)),
                ]),
                Positioned(right: 10, top: -4, child: RedDot(count: badge)),
              ],
            ),
          ),
        ),
      );
    }

    return Row(children: [
      item('📬', '邮箱', '/mail', badge: g.unreadMail),
      const SizedBox(width: 10),
      item('🏆', '活动', '/event', badge: g.liveEventName != null ? 1 : 0),
      const SizedBox(width: 10),
      item('🛍️', '商城', '/shop'),
      const SizedBox(width: 10),
      item('📦', '订单', '/order/list',
          badge: g.orders.where((o) => o.status == OrderStatus.unpaid).length),
    ]);
  }
}
