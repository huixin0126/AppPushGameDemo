import 'package:flutter_test/flutter_test.dart';
import 'package:app_push_game_demo/game/game_state.dart';

void main() {
  test('coins and mail state', () {
    final g = GameState.instance;
    final before = g.coins;
    g.addCoins(500);
    expect(g.coins, before + 500);
    final unread = g.unreadMail;
    g.addMail(MailItem(title: 't', from: 'f', reward: 10));
    expect(g.unreadMail, unread + 1);
  });

  test('claiming a gift mail gives coins and the costume once', () {
    final g = GameState.instance;
    g.setCostume(null);
    final coins = g.coins;
    final m = MailItem(title: '圣诞宝箱奖励', from: '圣诞活动', reward: 500, costume: '🧣');
    g.addMail(m);
    g.claimMail(m);
    expect(g.coins, coins + 500);
    expect(g.costume, '🧣');
    g.claimMail(m); // 重复领取无效
    expect(g.coins, coins + 500);
  });
}
