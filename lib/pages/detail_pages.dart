import 'package:material_ui/material_ui.dart';

import '../game/catalog.dart';
import '../game/game_state.dart';
import '../widgets/common.dart';
import 'contest_panel.dart';

/// 运营推送的落地页：订单详情、活动详情、公告页。
///
/// Deeplink（scheme 不区分 host 以外的部分，见 MainActivity）：
///   petgame://order/detail?id=ORD20261126001   （订单页见 order_pages.dart）
///   petgame://activity/detail?id=xmas2026
///   petgame://notice/detail?id=maint_1128
/// 路由名分别是 /order/detail、/activity/detail、/notice/detail，参数在 RouteSettings.arguments 里。

const detailLabel = TextStyle(color: GameColors.inkSoft, fontSize: 12);
const detailValue =
    TextStyle(color: GameColors.ink, fontSize: 15, fontWeight: FontWeight.w700);
const detailH1 =
    TextStyle(color: GameColors.ink, fontSize: 22, fontWeight: FontWeight.w900);

String? idOf(BuildContext context) {
  final a = ModalRoute.of(context)?.settings.arguments;
  if (a is Map) return a['id']?.toString();
  return null;
}

Widget infoRow(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 72, child: Text(k, style: detailLabel)),
          Expanded(child: Text(v, style: detailValue)),
        ],
      ),
    );

Widget notFound(String what, String? id) => Panel(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Text('🔍', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 8),
          Text('找不到$what', style: detailH1),
          const SizedBox(height: 6),
          Text('id = ${id ?? '（没有带 id）'}',
              style: const TextStyle(color: GameColors.inkSoft)),
        ],
      ),
    );

/// 页面底部：这次是从推送点进来的，就把 Deeplink 参数和 extras 显示出来。
class PushSourcePanel extends StatelessWidget {
  const PushSourcePanel({super.key, required this.id});
  final String? id;

  @override
  Widget build(BuildContext context) {
    final g = GameState.instance;
    final route = ModalRoute.of(context)?.settings.name ?? '';
    final at = g.lastPushExtrasAt;
    final recent =
        at != null && DateTime.now().difference(at) < const Duration(minutes: 1);
    return Panel(
      color: const Color(0xFFF3F0FF),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('打开方式（演示用）', style: detailLabel),
          const SizedBox(height: 4),
          Text('路由 $route  ·  id=$id',
              style: const TextStyle(
                  color: GameColors.ink, fontSize: 12, fontFamily: 'monospace')),
          if (recent && g.lastPushExtras.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('通知 extras：${g.lastPushExtras}',
                style: const TextStyle(
                    color: GameColors.ink,
                    fontSize: 12,
                    fontFamily: 'monospace')),
          ],
        ],
      ),
    );
  }
}

/// 活动 / 公告海报（`assets/posters/{id}.png`，和推送 big_pic_path 用的是同一张图）。
/// 没有海报的 id 不显示。
class PosterImage extends StatelessWidget {
  const PosterImage({super.key, required this.id, this.fallback});
  final String id;

  /// 没有海报时显示的内容（比如 emoji 标题块）。
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        // fallback 自己是圆角 Panel，这里统一裁圆角不影响
        borderRadius: BorderRadius.circular(20),
        child: Image.asset(
          'assets/posters/$id.png',
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// 回归礼包领取按钮：在活动页直接领，不走邮箱（奖励需要玩家主动领、只能领一次）。
class ComebackClaim extends StatelessWidget {
  const ComebackClaim({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameState.instance;
    return ListenableBuilder(
      listenable: g,
      builder: (context, _) {
        if (g.comebackClaimed) {
          return Center(
            child: Column(children: [
              const GameButton(
                  label: '✅ 已领取', onTap: null, color: Color(0xFFBDBDBD)),
              const SizedBox(height: 6),
              Text('领取时间 ${g.comebackClaimedAt}',
                  style: const TextStyle(color: GameColors.inkSoft, fontSize: 12)),
            ]),
          );
        }
        if (!g.comebackEligible) {
          return const Center(
            child: Column(children: [
              GameButton(label: '领取回归礼包', onTap: null, color: Color(0xFFBDBDBD)),
              SizedBox(height: 6),
              Text('仅限 7 天未登录的玩家（标签 inactive_7d）',
                  style: TextStyle(color: GameColors.inkSoft, fontSize: 12)),
            ]),
          );
        }
        return Center(
          child: GameButton(
            label: '🎁 领取回归礼包',
            onTap: () {
              if (!g.claimComeback()) return;
              g.showDemo(PushKind.notification, '回归礼包已领取 · 🪙+200  🐟+10');
              showDialog(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('🎉 欢迎回来！'),
                  content: Text('${g.petName}终于等到你了～\n获得 🪙200  🐟x10'),
                  actions: [
                    FilledButton(
                        onPressed: () {
                          Navigator.pop(c);
                          // 回到首页喂猫（冷启动时栈是 首页 + 详情，也能回去）
                          Navigator.of(context).popUntil((r) => r.isFirst);
                        },
                        child: const Text('去喂猫咪')),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class ActivityDetailPage extends StatelessWidget {
  const ActivityDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    final id = idOf(context);
    final a = Catalog.activity(id);
    return GamePage(
      title: '活动详情',
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (a == null)
            notFound('活动', id)
          else ...[
            PosterImage(
              id: a.id,
              fallback: Panel(
              color: const Color(0xFFFFF0F5),
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(a.icon, style: const TextStyle(fontSize: 64)),
                  const SizedBox(height: 6),
                  Text(a.name, style: detailH1, textAlign: TextAlign.center),
                  const SizedBox(height: 4),
                  Text('活动时间：${a.period}',
                      style: const TextStyle(color: GameColors.inkSoft)),
                ],
              ),
            ),
            ),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('活动说明', style: detailLabel),
                  const SizedBox(height: 4),
                  Text(a.desc,
                      style: const TextStyle(color: GameColors.ink, height: 1.5)),
                  const SizedBox(height: 12),
                  const Text('奖励', style: detailLabel),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final r in a.rewards)
                        Chip(
                            label: Text(r),
                            backgroundColor: const Color(0xFFFFF7E0)),
                    ],
                  ),
                  if (a.id == 'comeback7') ...[
                    const SizedBox(height: 12),
                    const ComebackClaim(),
                  ] else if (a.id != 'contest2026') ...[
                    const SizedBox(height: 12),
                    Center(
                      child: GameButton(
                        label: '参加活动',
                        onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('已参加「${a.name}」（演示）'))),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (a.id == 'contest2026') ...[
              const SizedBox(height: 12),
              const ContestPanel(),
            ],
          ],
          const SizedBox(height: 12),
          PushSourcePanel(id: id),
        ],
      ),
    );
  }
}

class NoticePage extends StatelessWidget {
  const NoticePage({super.key});

  @override
  Widget build(BuildContext context) {
    final id = idOf(context);
    final n = Catalog.notice(id);
    return GamePage(
      title: '公告',
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (n == null)
            notFound('公告', id)
          else ...[
            PosterImage(id: n.id),
            Panel(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(n.icon, style: const TextStyle(fontSize: 40)),
                      const SizedBox(width: 10),
                      Expanded(child: Text(n.title, style: detailH1)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(n.time, style: detailLabel),
                  const Divider(height: 24),
                  Text(n.body,
                      style: const TextStyle(
                          color: GameColors.ink, fontSize: 15, height: 1.6)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          PushSourcePanel(id: id),
        ],
      ),
    );
  }
}
