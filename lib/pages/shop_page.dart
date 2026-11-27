import 'package:material_ui/material_ui.dart';

import '../game/game_state.dart';
import '../widgets/common.dart';
import 'order_pages.dart';

/// 商城：应用内消息（礼包弹窗）的演示落点。购买为模拟，不接支付。
class ShopPage extends StatelessWidget {
  const ShopPage({super.key});

  static const _packs = [
    ('🐟', '一袋猫粮', '猫粮 x10', '🪙 200', 'food'),
    ('💎', '一小袋钻石', '💎 x60', '¥6', 'gems60'),
    ('🎁', '新手礼包', '💎 x300 + 🐟 x30', '¥30', 'starter'),
    ('🧣', '圣诞装扮通行证', '圣诞围巾装扮 + 每日 💎 x100', '¥68', 'season'),
    ('👑', 'VIP 月卡', '宠物戴上小皇冠 + 每日 🐟 x5', '¥30', 'vip'),
  ];

  void _buy(BuildContext context, String id) {
    final g = GameState.instance;
    if (id == 'food') {
      // 金币购买：游戏内货币，不走订单。
      if (g.coins < 200) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('金币不足')));
        return;
      }
      g.addCoins(-200);
      g.addFood(10);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('购买成功，猫粮 +10')));
      return;
    }
    // 付费商品：下单（待支付）→ 支付（已付款）→ 发货（已到账）。
    // 真实游戏里发货成功后服务端会推“购买成功，xx 已到账”，点击进订单详情。
    final (icon, name, desc, price, sku) = _packs.firstWhere((p) => p.$5 == id);
    final o = g.createOrder(
        sku: sku, item: name, icon: icon, amount: desc, price: price);
    showPayDialog(context, o);
  }

  @override
  Widget build(BuildContext context) {
    return GamePage(
      title: '商城',
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: _packs.length + 1,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          if (i == 0) return const MyOrdersEntry();
          final (icon, name, desc, price, id) = _packs[i - 1];
          return Panel(
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF0F5),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(icon, style: const TextStyle(fontSize: 30)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              color: GameColors.ink,
                              fontSize: 16,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(desc,
                          style: const TextStyle(
                              color: GameColors.inkSoft, fontSize: 12)),
                    ],
                  ),
                ),
                GameButton(label: price, onTap: () => _buy(context, id)),
              ],
            ),
          );
        },
      ),
    );
  }
}
