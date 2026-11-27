import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../game/game_state.dart';
import '../push/push_service.dart';
import '../widgets/common.dart';

/// 调试页：RegistrationID（控制台按设备推送用）、用户标签（按分群推送用）、事件日志。
class DebugPage extends StatelessWidget {
  const DebugPage({super.key});

  static const _allTags = ['vip', 'payer', 'new_user', 'inactive_7d'];

  @override
  Widget build(BuildContext context) {
    final g = GameState.instance;
    const label = TextStyle(color: GameColors.inkSoft, fontSize: 12);
    const value = TextStyle(color: GameColors.ink, fontWeight: FontWeight.w700);

    return GamePage(
      title: '调试 / 设备信息',
      child: ListenableBuilder(
        listenable: g,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('连接状态', style: label),
                  Text(g.connectStatus, style: value),
                  const SizedBox(height: 10),
                  const Text('RegistrationID（点击复制，控制台“指定设备”推送用）',
                      style: label),
                  InkWell(
                    onTap: g.registrationId.isEmpty
                        ? null
                        : () {
                            Clipboard.setData(
                                ClipboardData(text: g.registrationId));
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('已复制')));
                          },
                    child: Text(
                        g.registrationId.isEmpty ? '获取中…' : g.registrationId,
                        style: value),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _AliasPanel(), // 不能 const：alias 从服务端同步回来后要重绘
            const SizedBox(height: 12),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('用户标签（控制台按“标签”推送，演示精准触达）', style: label),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in _allTags)
                        FilterChip(
                          label: Text(t),
                          selected: g.tags.contains(t),
                          onSelected: (on) {
                            final next = {...g.tags};
                            on ? next.add(t) : next.remove(t);
                            PushService.setTags(next);
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Panel(
              child: Row(
                children: [
                  const Expanded(
                    child: Text('显示“演示标签”（录视频时打开）',
                        style: TextStyle(
                            color: GameColors.ink, fontWeight: FontWeight.w700)),
                  ),
                  Switch(
                      value: g.showDemoLabels,
                      onChanged: (_) => g.toggleDemoLabels()),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('本地模拟（无网络时预演动画用，不经过 EngageLab）',
                      style: label),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    OutlinedButton(
                      onPressed: () {
                        g.addCoins(500);
                        g.showDemo(PushKind.custom, '金币 +500（本地模拟）');
                      },
                      child: const Text('模拟自定义消息'),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        g.addMail(MailItem(
                            title: '好友 Luna 送你 200 金币', from: 'Luna', reward: 200));
                        g.showDemo(PushKind.custom, '新邮件 +1（本地模拟）');
                      },
                      child: const Text('模拟新邮件'),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        g.setCostume(g.costume == null ? '🧣' : null);
                        g.showDemo(PushKind.custom, '换装（本地模拟）');
                      },
                      child: const Text('模拟换装'),
                    ),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('SDK 事件日志', style: label),
                  const SizedBox(height: 6),
                  if (g.logs.isEmpty)
                    const Text('暂无', style: TextStyle(color: GameColors.inkSoft)),
                  for (final l in g.logs.take(40))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(l,
                          style: const TextStyle(
                              color: GameColors.inkSoft,
                              fontSize: 11,
                              fontFamily: 'monospace')),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// 别名（alias）：一般填游戏账号 ID。订单成功、活动报名成功这类“只发给这个玩家”的推送用它。
class _AliasPanel extends StatefulWidget {
  const _AliasPanel();

  @override
  State<_AliasPanel> createState() => _AliasPanelState();
}

class _AliasPanelState extends State<_AliasPanel> {
  final g = GameState.instance;
  late final TextEditingController _c =
      TextEditingController(text: g.alias.isEmpty ? 'player_1001' : g.alias);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('别名 alias（控制台 / API 按“别名”推送，一般填账号 ID）',
              style: TextStyle(color: GameColors.inkSoft, fontSize: 12)),
          const SizedBox(height: 4),
          Text('当前：${g.alias.isEmpty ? '未设置' : g.alias}',
              style: const TextStyle(
                  color: GameColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _c,
                  decoration: const InputDecoration(
                      isDense: true, border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  PushService.setAlias(_c.text.trim());
                  setState(() {});
                },
                child: const Text('设置'),
              ),
              const SizedBox(width: 4),
              TextButton(
                onPressed: () {
                  PushService.setAlias('');
                  setState(() {});
                },
                child: const Text('清除'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
