import 'package:material_ui/material_ui.dart';

import '../game/game_state.dart';
import '../widgets/common.dart';

/// 邮箱：自定义消息 {"action":"new_mail",...}，或点击带 mail_title 的应用内消息，
/// 会实时插入一封新邮件并点亮红点。
class MailPage extends StatelessWidget {
  const MailPage({super.key});

  static String _attachment(MailItem m) {
    final parts = [
      if (m.reward > 0) '🪙${m.reward}',
      if (m.costume != null) m.costume!,
    ];
    return parts.isEmpty ? '' : '  ·  附件 ${parts.join(' + ')}';
  }

  @override
  Widget build(BuildContext context) {
    final g = GameState.instance;
    return GamePage(
      title: '邮箱',
      child: ListenableBuilder(
        listenable: g,
        builder: (context, _) => ListView.separated(
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: g.mails.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final m = g.mails[i];
            return Panel(
              child: Row(
                children: [
                  Text(m.claimed ? '📭' : '📩',
                      style: const TextStyle(fontSize: 28)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.title,
                            style: const TextStyle(
                                color: GameColors.ink,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(
                            '来自 ${m.from}${_attachment(m)}',
                            style: const TextStyle(
                                color: GameColors.inkSoft, fontSize: 12)),
                      ],
                    ),
                  ),
                  GameButton(
                    label: m.claimed ? '已领取' : '领取',
                    color: m.claimed ? const Color(0xFFEDE3DE) : GameColors.gold,
                    textColor:
                        m.claimed ? GameColors.inkSoft : Colors.white,
                    onTap: m.claimed ? null : () => g.claimMail(m),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
