import 'package:material_ui/material_ui.dart';

import '../game/catalog.dart';
import '../game/game_state.dart';
import '../widgets/common.dart';
import 'detail_pages.dart';

/// 订单相关页面：
///   我的订单  /order/list               petgame://order/list（可带 ?status=delivered 预选筛选）
///   订单详情  /order/detail?id=ORD...    petgame://order/detail?id=ORD20261126001
///
/// 状态流转：待支付 →（支付）→ 已付款 →（服务端发货）→ 已到账；
///          待支付 →（取消 / 超时）→ 已关闭；已到账 →（退款）→ 已退款。

Color statusColor(OrderStatus s) => switch (s) {
      OrderStatus.unpaid => const Color(0xFFF5A623),
      OrderStatus.paid => const Color(0xFF4FA3F7),
      OrderStatus.delivered => const Color(0xFF3BB273),
      OrderStatus.refunding => const Color(0xFFB07CE8),
      OrderStatus.closed => const Color(0xFF9E9E9E),
      OrderStatus.refunded => const Color(0xFFE5675C),
    };

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final c = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status.label,
          style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 12)),
    );
  }
}

/// 模拟支付弹窗（Demo 不接真实支付）。
Future<void> showPayDialog(BuildContext context, Order o) async {
  final g = GameState.instance;
  final pay = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('确认支付（演示）'),
      content: Text('${o.icon} ${o.item}\n订单号 ${o.id}\n应付 ${o.price}'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false), child: const Text('稍后支付')),
        FilledButton(
            onPressed: () => Navigator.pop(c, true), child: Text('支付 ${o.price}')),
      ],
    ),
  );
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final nav = Navigator.of(context);
  messenger.hideCurrentSnackBar();
  if (pay == true) {
    g.payOrder(o);
    messenger.showSnackBar(SnackBar(
      persist: false, // 带按钮的提示条默认不消失，会挡住页面底部按钮
      duration: const Duration(seconds: 4),
      content: Text('支付成功，正在发货…  ${o.id}'),
      action: SnackBarAction(
          label: '查看订单',
          onPressed: () => nav.pushNamed('/order/detail?id=${o.id}')),
    ));
  } else {
    messenger.showSnackBar(SnackBar(
      persist: false, // 带按钮的提示条默认不消失，会挡住页面底部按钮
      duration: const Duration(seconds: 4),
      content: Text('订单待支付，可在“我的订单”里继续支付  ${o.id}'),
      action: SnackBarAction(
          label: '查看订单',
          onPressed: () => nav.pushNamed('/order/detail?id=${o.id}')),
    ));
  }
}

/// 申请退款：选原因 → 退款中 → 约 3 秒后已退款（Demo 模拟审核），收回商品。
Future<void> showRefundDialog(BuildContext context, Order o) async {
  const reasons = ['买错了 / 不想要了', '商品未到账或数量不对', '重复购买', '其他原因'];
  final reason = await showDialog<String>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text('申请退款  ${o.price}'),
      children: [
        for (final r in reasons)
          SimpleDialogOption(
              onPressed: () => Navigator.pop(c, r), child: Text(r)),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(c),
          child: const Text('不退了',
              style: TextStyle(color: GameColors.inkSoft)),
        ),
      ],
    ),
  );
  if (reason == null || !context.mounted) return;
  GameState.instance.requestRefund(o, reason: reason);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(
        content: Text('退款申请已提交，退款成功后已发放的商品会被收回')));
}

/// 商城顶部的“我的订单”入口。
class MyOrdersEntry extends StatelessWidget {
  const MyOrdersEntry({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameState.instance;
    return ListenableBuilder(
      listenable: g,
      builder: (context, _) {
        final unpaid =
            g.orders.where((o) => o.status == OrderStatus.unpaid).length;
        return InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.pushNamed(context, '/order/list'),
          child: Panel(
            child: Row(children: [
              const Text('📦', style: TextStyle(fontSize: 26)),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('我的订单',
                    style: TextStyle(
                        color: GameColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
              ),
              if (unpaid > 0)
                Text('$unpaid 笔待支付  ',
                    style: TextStyle(
                        color: statusColor(OrderStatus.unpaid),
                        fontWeight: FontWeight.w700)),
              const Icon(Icons.chevron_right, color: GameColors.inkSoft),
            ]),
          ),
        );
      },
    );
  }
}

class OrderListPage extends StatefulWidget {
  const OrderListPage({super.key});

  @override
  State<OrderListPage> createState() => _OrderListPageState();
}

class _OrderListPageState extends State<OrderListPage> {
  OrderStatus? _filter;
  bool _init = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final a = ModalRoute.of(context)?.settings.arguments;
    final s = a is Map ? a['status']?.toString() : null;
    for (final v in OrderStatus.values) {
      if (v.name == s) _filter = v;
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = GameState.instance;
    return GamePage(
      title: '我的订单',
      child: ListenableBuilder(
        listenable: g,
        builder: (context, _) {
          final list = g.orders
              .where((o) => _filter == null || o.status == _filter)
              .toList();
          return Column(children: [
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _chip('全部', null, g.orders.length),
                  for (final s in OrderStatus.values)
                    _chip(s.label, s,
                        g.orders.where((o) => o.status == s).length),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: list.isEmpty
                  ? const Center(
                      child: Text('没有这个状态的订单',
                          style: TextStyle(color: GameColors.inkSoft)))
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) => _OrderTile(list[i]),
                    ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _chip(String label, OrderStatus? s, int n) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text('$label $n'),
          selected: _filter == s,
          onSelected: (_) => setState(() => _filter = s),
        ),
      );
}

class _OrderTile extends StatelessWidget {
  const _OrderTile(this.o);
  final Order o;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => Navigator.pushNamed(context, '/order/detail?id=${o.id}'),
      child: Panel(
        child: Row(children: [
          Text(o.icon, style: const TextStyle(fontSize: 30)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(o.item,
                    style: const TextStyle(
                        color: GameColors.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('${o.id}  ·  ${o.createdAt}',
                    style: const TextStyle(
                        color: GameColors.inkSoft, fontSize: 11)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(o.price,
                  style: const TextStyle(
                      color: GameColors.ink, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              StatusBadge(o.status),
            ],
          ),
        ]),
      ),
    );
  }
}

class OrderDetailPage extends StatelessWidget {
  const OrderDetailPage({super.key});

  static String _headline(Order o) => switch (o.status) {
        OrderStatus.unpaid => '等待支付',
        OrderStatus.paid => '已付款，正在发货…',
        OrderStatus.delivered => '购买成功，${o.amount} 已到账',
        OrderStatus.refunding => '退款申请已提交，正在审核…',
        OrderStatus.closed => '订单已关闭',
        OrderStatus.refunded => '已退款，${o.price} 已原路退回',
      };

  @override
  Widget build(BuildContext context) {
    final id = idOf(context);
    final g = GameState.instance;
    return GamePage(
      title: '订单详情',
      child: ListenableBuilder(
        listenable: g,
        builder: (context, _) {
          final o = g.findOrder(id);
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (o == null)
                notFound('订单', id)
              else ...[
                Panel(
                  color: statusColor(o.status).withValues(alpha: 0.10),
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    Text(o.icon, style: const TextStyle(fontSize: 56)),
                    const SizedBox(height: 6),
                    Text('${o.status.icon} ${o.status.label}',
                        style: detailH1),
                    const SizedBox(height: 4),
                    Text(_headline(o),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: GameColors.inkSoft,
                            fontWeight: FontWeight.w700)),
                  ]),
                ),
                const SizedBox(height: 12),
                Panel(child: _Timeline(o)),
                const SizedBox(height: 12),
                Panel(
                  child: Column(children: [
                    infoRow('订单号', o.id),
                    infoRow('商品', o.item),
                    infoRow('内容', o.amount),
                    infoRow('金额', o.price),
                    infoRow('下单时间', o.createdAt),
                    infoRow('状态', o.status.label),
                    if (o.note != null) infoRow('备注', o.note!),
                  ]),
                ),
                if (o.status == OrderStatus.unpaid) ...[
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: GameButton(
                        label: '取消订单',
                        color: Colors.white,
                        textColor: GameColors.inkSoft,
                        onTap: () => g.cancelOrder(o),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GameButton(
                          label: '去支付 ${o.price}',
                          onTap: () => showPayDialog(context, o)),
                    ),
                  ]),
                ],
                if (o.status == OrderStatus.delivered) ...[
                  const SizedBox(height: 12),
                  GameButton(
                    label: '申请退款',
                    color: Colors.white,
                    textColor: statusColor(OrderStatus.refunded),
                    onTap: () => showRefundDialog(context, o),
                  ),
                ],
              ],
              const SizedBox(height: 12),
              PushSourcePanel(id: id),
            ],
          );
        },
      ),
    );
  }
}

/// 状态进度：下单 → 付款 → 到账（关闭 / 退款单独显示一步）。
class _Timeline extends StatelessWidget {
  const _Timeline(this.o);
  final Order o;

  @override
  Widget build(BuildContext context) {
    final steps = <(String, String?)>[
      ('下单', o.createdAt),
      if (o.status == OrderStatus.closed)
        ('已关闭', o.closedAt)
      else ...[
        ('付款', o.paidAt),
        ('到账', o.deliveredAt),
        if (o.status == OrderStatus.refunding ||
            o.status == OrderStatus.refunded) ...[
          ('申请退款', o.refundRequestedAt),
          ('退款完成', o.refundedAt),
        ],
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('订单进度', style: detailLabel),
        const SizedBox(height: 8),
        for (final (name, at) in steps)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Icon(at != null ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 18,
                  color: at != null
                      ? statusColor(o.status)
                      : GameColors.inkSoft.withValues(alpha: 0.5)),
              const SizedBox(width: 10),
              SizedBox(width: 84, child: Text(name, style: detailValue)),
              Text(at ?? '—',
                  style: const TextStyle(color: GameColors.inkSoft, fontSize: 13)),
            ]),
          ),
      ],
    );
  }
}
