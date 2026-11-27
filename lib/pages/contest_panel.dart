import 'package:material_ui/material_ui.dart';

import '../game/catalog.dart';
import '../game/game_state.dart';
import '../widgets/common.dart';
import 'detail_pages.dart';

/// 萌宠选美大赛（活动 contest2026）的玩法面板：报名 → 拉票 → 排行榜 → 结束发奖。
class ContestPanel extends StatelessWidget {
  const ContestPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameState.instance;
    return ListenableBuilder(
      listenable: g,
      builder: (context, _) {
        final rank = g.contestRank;
        // 排行榜：其他参赛宠物 + 自己（报名后才上榜）。
        final board = <(String, String, int, bool)>[
          for (final c in Catalog.contestants) (c.icon, c.name, c.votes, false),
          if (g.contestJoined) (g.costume ?? '🐱', g.petName, g.contestVotes, true),
        ]..sort((a, b) => b.$3.compareTo(a.$3));

        void toast(String t) => ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(t)));

        return Column(children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('我的参赛状态', style: detailLabel),
                const SizedBox(height: 6),
                if (!g.contestJoined)
                  const Text('还没报名', style: detailValue)
                else ...[
                  infoRow('报名时间', g.contestJoinedAt!),
                  infoRow('票数', '${g.contestVotes} 票'),
                  infoRow(g.contestSettled ? '最终名次' : '当前名次',
                      '第 ${g.contestFinalRank ?? rank} 名'),
                  if (!g.contestSettled)
                    infoRow('今日拉票', '还剩 ${g.contestVotesLeftToday} 次'),
                  if (g.contestSettled) infoRow('状态', '活动已结束，奖励已发到邮箱'),
                ],
                const SizedBox(height: 12),
                if (!g.contestJoined)
                  Center(
                    child: GameButton(
                      label: '立即报名',
                      onTap: () {
                        g.joinContest();
                        toast('报名成功！快去拉票吧（真实游戏里会收到“报名成功”推送）');
                      },
                    ),
                  )
                else if (!g.contestSettled)
                  Center(
                    child: GameButton(
                      label: '拉票 +${GameState.contestVotesEach}'
                          '（剩 ${g.contestVotesLeftToday} 次）',
                      onTap: g.contestVotesLeftToday <= 0
                          ? null
                          : () {
                              g.voteContest();
                              toast('拉票成功，现在第 ${g.contestRank} 名');
                            },
                    ),
                  )
                else
                  Center(
                    child: GameButton(
                      label: '去邮箱领奖',
                      onTap: () => Navigator.pushNamed(context, '/mail'),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('人气排行榜', style: detailLabel),
                const SizedBox(height: 6),
                for (var i = 0; i < board.length; i++)
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: board[i].$4 ? const Color(0xFFFFE3EE) : null,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(children: [
                      SizedBox(
                        width: 34,
                        child: Text(
                            i < 3 ? ['🥇', '🥈', '🥉'][i] : '${i + 1}',
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w800)),
                      ),
                      Text(board[i].$1, style: const TextStyle(fontSize: 22)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                            board[i].$4 ? '${board[i].$2}（我）' : board[i].$2,
                            style: detailValue),
                      ),
                      Text('${board[i].$3} 票',
                          style: const TextStyle(color: GameColors.inkSoft)),
                    ]),
                  ),
                const SizedBox(height: 4),
                const Text('前三名额外获得 🕶️ 酷酷墨镜（限定装扮）',
                    style: TextStyle(color: GameColors.inkSoft, fontSize: 12)),
              ],
            ),
          ),
          if (g.contestJoined && !g.contestSettled) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                final r = g.settleContest();
                if (r != null) toast('活动结束 · $r');
              },
              child: const Text('结束活动并发奖（演示）'),
            ),
          ],
        ]);
      },
    );
  }
}
