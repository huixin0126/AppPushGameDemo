import 'package:material_ui/material_ui.dart';

import '../game/catalog.dart';
import '../game/game_state.dart';
import '../widgets/common.dart';

/// 活动中心（首页“活动”，路由 /event，Deeplink gamedemo://app/event）。
///
/// 活动内容只放在这里（活动列表 + 详情页），推送只负责“通知 + 带人进来”：
///   通知消息 intent = petgame://activity/detail?id=xxx → 直接进详情；
///   应用内消息按钮 → 同样的 Deeplink。
/// 所以不管用户有没有点到推送，在活动页都能看到同样的活动。
class EventPage extends StatelessWidget {
  const EventPage({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameState.instance;
    final listed = Catalog.activities.where((a) => a.listed);
    final running = listed.where((a) => !a.upcoming).toList();
    final upcoming = listed.where((a) => a.upcoming).toList();
    return GamePage(
      title: '活动',
      child: ListenableBuilder(
        listenable: g,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            // 限时活动：自定义消息 live_event 实时开关（喂食金币翻倍）。
            if (g.liveEventName != null) ...[
              Panel(
                color: const Color(0xFFFFF3D6),
                child: Row(children: [
                  const Text('⚡', style: TextStyle(fontSize: 26)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('限时进行中：${g.liveEventName}',
                        style: const TextStyle(
                            color: GameColors.ink, fontWeight: FontWeight.w800)),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
            ],
            const _SectionTitle('进行中'),
            for (final a in running) _ActivityCard(a),
            if (upcoming.isNotEmpty) ...[
              const _SectionTitle('即将开始'),
              for (final a in upcoming) _ActivityCard(a),
            ],
            const _SectionTitle('公告'),
            for (final n in Catalog.notices) _NoticeRow(n),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Text(text,
            style: const TextStyle(
                color: GameColors.ink,
                fontSize: 16,
                fontWeight: FontWeight.w900)),
      );
}

Widget _badge(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(10)),
      child: Text(t,
          style: const TextStyle(
              color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
    );

/// 活动卡片：海报 + 名称 + 时间 + 角标，点击进详情。
class _ActivityCard extends StatelessWidget {
  const _ActivityCard(this.a);
  final Activity a;

  @override
  Widget build(BuildContext context) {
    final g = GameState.instance;
    final joined = a.id == 'contest2026' && g.contestJoined;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () =>
            Navigator.pushNamed(context, '/activity/detail?id=${a.id}'),
        child: Panel(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
                child: AspectRatio(
                  aspectRatio: 2,
                  child: Image.asset(
                    'assets/posters/${a.id}.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: const Color(0xFFFFF0F5),
                      alignment: Alignment.center,
                      child: Text(a.icon, style: const TextStyle(fontSize: 56)),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.name,
                            style: const TextStyle(
                                color: GameColors.ink,
                                fontSize: 16,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text('活动时间：${a.period}',
                            style: const TextStyle(
                                color: GameColors.inkSoft, fontSize: 12)),
                      ],
                    ),
                  ),
                  if (joined) ...[
                    _badge('已报名', const Color(0xFF3BB273)),
                    const SizedBox(width: 6),
                  ],
                  if (a.audience != null) ...[
                    _badge(a.audience!, GameColors.gold),
                    const SizedBox(width: 6),
                  ],
                  if (a.upcoming) _badge('即将开始', const Color(0xFF4FA3F7)),
                  const Icon(Icons.chevron_right, color: GameColors.inkSoft),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow(this.n);
  final Notice n;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.pushNamed(context, '/notice/detail?id=${n.id}'),
          child: Panel(
            child: Row(children: [
              Text(n.icon, style: const TextStyle(fontSize: 26)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(n.title,
                        style: const TextStyle(
                            color: GameColors.ink, fontWeight: FontWeight.w800)),
                    Text(n.time,
                        style: const TextStyle(
                            color: GameColors.inkSoft, fontSize: 12)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: GameColors.inkSoft),
            ]),
          ),
        ),
      );
}
