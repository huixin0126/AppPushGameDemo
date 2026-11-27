import 'dart:async';

import 'package:flutter/foundation.dart';

import 'catalog.dart';

/// 推送消息类型，用于演示标签（视频里让观众一眼看出是哪种消息）。
enum PushKind { notification, custom, inApp }

extension PushKindLabel on PushKind {
  String get label => switch (this) {
        PushKind.notification => '通知消息',
        PushKind.custom => '自定义消息',
        PushKind.inApp => '应用内消息',
      };

  String get hint => switch (this) {
        PushKind.notification => '系统通知栏 · App 关闭也能收到',
        PushKind.custom => '无系统提示 · App 自己处理数据',
        PushKind.inApp => 'App 内弹窗 · 用户活跃时触达',
      };
}

class MailItem {
  MailItem(
      {required this.title, required this.from, this.reward = 0, this.costume})
      : time = DateTime.now();

  final String title;
  final String from;
  final int reward;

  /// 附件里的装扮（emoji），领取后宠物换上。null = 没有装扮。
  final String? costume;
  final DateTime time;
  bool claimed = false;
}

/// 一次“演示标签”事件：底部弹出的小胶囊。
class DemoEvent {
  DemoEvent(this.kind, this.detail) : id = _next++;
  static int _next = 0;
  final int id;
  final PushKind kind;
  final String detail;
}

/// 全局游戏状态（萌宠养成）。演示用，不做持久化。
class GameState extends ChangeNotifier {
  GameState._() {
    // 饱食度随时间慢慢下降，让“咪咪饿了”的通知更真实。
    Timer.periodic(const Duration(seconds: 30), (_) {
      if (fullness > 0) {
        fullness--;
        notifyListeners();
      }
    });
  }
  static final GameState instance = GameState._();

  final String petName = '咪咪';
  int level = 7;

  int coins = 1280;
  int gems = 36;

  /// 猫粮库存（喂一次消耗 1 份）。
  int food = 5;

  /// 饱食度 0–100。
  int fullness = 40;
  final int maxFullness = 100;

  /// VIP：宠物戴小皇冠。
  bool vip = false;

  /// 当前装扮（emoji），null = 没有装扮。
  String? costume;

  /// 衣柜：已拥有的装扮（按获得顺序）。
  final List<String> ownedCostumes = ['🎀'];

  /// 新获得、还没在衣柜里看过的装扮（首页“装扮”按钮红点）。
  final Set<String> newCostumes = {};

  /// 服务端通过自定义消息下发的“限时活动”开关。
  String? liveEventName;

  final List<MailItem> mails = [
    MailItem(title: '欢迎来到喵喵小屋！', from: '系统', reward: 100),
  ];
  int get unreadMail => mails.where((m) => !m.claimed).length;

  String get mood => fullness >= 70
      ? '超开心'
      : fullness >= 30
          ? '还不错'
          : '肚子饿了';

  String get petEmoji => fullness >= 70
      ? '😻'
      : fullness >= 30
          ? '🐱'
          : '😿';

  /// 每次喂食的金币奖励（限时活动期间翻倍）。
  int get feedReward => liveEventName != null ? 20 : 10;

  /// 是否在画面上显示“演示标签”（录视频时打开，给客户实机体验时可关闭）。
  bool showDemoLabels = true;
  DemoEvent? lastDemoEvent;

  /// 最近一次金币变化，用于播放 “+500” 飘字动画。
  int lastCoinDelta = 0;
  int coinAnimTick = 0;
  DateTime lastCoinAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// 每喂一次 +1，用于播放宠物跳动和爱心动画。
  int feedTick = 0;

  String registrationId = '';
  String connectStatus = '连接中…';
  final Set<String> tags = {};
  String alias = '';
  final List<String> logs = [];

  /// 订单：预置的演示订单 + 商城里“购买”生成的订单（最新的在前）。
  final List<Order> orders = [...Catalog.orders.reversed];

  Order? findOrder(String? id) {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  int _orderSeq = 3;

  static String _now() {
    final t = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  /// 下单：生成“待支付”订单，还没扣钱、没发货。
  Order createOrder({
    required String sku,
    required String item,
    required String icon,
    required String amount,
    required String price,
  }) {
    final t = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final o = Order(
      id: 'ORD${t.year}${two(t.month)}${two(t.day)}${(_orderSeq++).toString().padLeft(3, '0')}',
      sku: sku,
      item: item,
      icon: icon,
      amount: amount,
      price: price.contains('.') ? price : '$price.00',
      createdAt: _now(),
      status: OrderStatus.unpaid,
    );
    orders.insert(0, o);
    notifyListeners();
    return o;
  }

  /// 模拟支付成功 → 已付款；约 2 秒后“服务端发货” → 已到账，这时才把商品发给玩家。
  void payOrder(Order o) {
    if (o.status != OrderStatus.unpaid) return;
    o.status = OrderStatus.paid;
    o.paidAt = _now();
    notifyListeners();
    Timer(const Duration(seconds: 2), () => _deliver(o));
  }

  void _deliver(Order o) {
    if (o.status != OrderStatus.paid) return;
    _grant(o.sku);
    o.status = OrderStatus.delivered;
    o.deliveredAt = _now();
    notifyListeners();
  }

  /// 取消待支付订单 → 已关闭。
  void cancelOrder(Order o, {String note = '玩家取消订单'}) {
    if (o.status != OrderStatus.unpaid) return;
    o.status = OrderStatus.closed;
    o.closedAt = _now();
    o.note = note;
    notifyListeners();
  }

  /// 申请退款：已到账 → 退款中；约 3 秒后“审核通过” → 已退款，并收回已发放的商品。
  void requestRefund(Order o, {String reason = '玩家申请退款'}) {
    if (o.status != OrderStatus.delivered) return;
    o.status = OrderStatus.refunding;
    o.refundRequestedAt = _now();
    o.note = reason;
    notifyListeners();
    Timer(const Duration(seconds: 3), () {
      if (o.status != OrderStatus.refunding) return;
      _revoke(o.sku);
      o.status = OrderStatus.refunded;
      o.refundedAt = _now();
      o.note = '$reason，已原路退回 ${o.price}';
      notifyListeners();
    });
  }

  /// 退款后收回商品（预置订单没有 sku，不收回）。
  void _revoke(String sku) {
    // 已经花掉的不倒扣成负数。
    void addGems(int d) => this.addGems(-(-d).clamp(0, gems));
    void addFood(int d) => this.addFood(-(-d).clamp(0, food));
    switch (sku) {
      case 'gems60':
        addGems(-60);
      case 'starter':
        addGems(-300);
        addFood(-30);
      case 'season':
        removeCostume('🧣');
        addGems(-100);
      case 'vip':
        setVip(false);
        addFood(-5);
    }
  }

  /// 按商品发货。
  void _grant(String sku) {
    switch (sku) {
      case 'gems60':
        addGems(60);
      case 'starter':
        addGems(300);
        addFood(30);
      case 'season':
        unlockCostume('🧣', equip: true);
        addGems(100);
      case 'vip':
        setVip(true);
        addFood(5);
    }
  }

  // ---------------------------------------------------------------------------
  // 回归礼包（活动 comeback7）：只给 inactive_7d 的玩家，在活动页直接领取，只能领一次。
  // ---------------------------------------------------------------------------
  static const comebackTag = 'inactive_7d';
  String? comebackClaimedAt;

  bool get comebackEligible => tags.contains(comebackTag);
  bool get comebackClaimed => comebackClaimedAt != null;

  /// 领取回归礼包：🪙200 + 🐟10。没资格或已领过返回 false。
  bool claimComeback() {
    if (!comebackEligible || comebackClaimed) return false;
    comebackClaimedAt = _now();
    addFood(10);
    addCoins(200);
    return true;
  }

  // ---------------------------------------------------------------------------
  // 萌宠选美大赛：报名 → 每天拉票 3 次（每次 +30）→ 活动结束按排名发奖（邮件）。
  // 真实游戏里报名成功、奖励发放都会推通知（场景 3），点击进活动详情 contest2026。
  // ---------------------------------------------------------------------------
  static const contestVotesPerDay = 3;
  static const contestVotesEach = 30;

  bool contestJoined = false;
  String? contestJoinedAt;
  int contestVotes = 0;
  int _votesToday = 0;
  String _voteDay = '';

  /// 已结算时的名次（null = 还没结算）。
  int? contestFinalRank;

  /// 当前名次（1 开始），没报名时为 null。
  int? get contestRank {
    if (!contestJoined) return null;
    return Catalog.contestants.where((c) => c.votes > contestVotes).length + 1;
  }

  int get contestVotesLeftToday {
    final today = _now().substring(0, 10);
    return _voteDay == today
        ? contestVotesPerDay - _votesToday
        : contestVotesPerDay;
  }

  bool get contestSettled => contestFinalRank != null;

  void joinContest() {
    if (contestJoined) return;
    contestJoined = true;
    contestJoinedAt = _now();
    notifyListeners();
  }

  /// 拉票：每天 3 次。返回是否成功。
  bool voteContest() {
    if (!contestJoined || contestSettled || contestVotesLeftToday <= 0) {
      return false;
    }
    final today = _now().substring(0, 10);
    if (_voteDay != today) {
      _voteDay = today;
      _votesToday = 0;
    }
    _votesToday++;
    contestVotes += contestVotesEach;
    notifyListeners();
    return true;
  }

  /// 活动结束：按名次发奖励邮件。前三名带 🕶️ 酷酷墨镜。返回奖励说明。
  String? settleContest() {
    if (!contestJoined || contestSettled) return null;
    final rank = contestRank!;
    contestFinalRank = rank;
    final (title, coins, costume) = switch (rank) {
      1 => ('萌宠选美大赛 🥇 冠军奖励', 500, '🕶️'),
      2 || 3 => ('萌宠选美大赛 第 $rank 名奖励', 200, '🕶️'),
      _ => ('萌宠选美大赛 参与奖', 50, null),
    };
    addMail(MailItem(
        title: title, from: '萌宠选美大赛', reward: coins, costume: costume));
    return '第 $rank 名：🪙$coins${costume != null ? ' + $costume 酷酷墨镜' : ''}（已发到邮箱）';
  }

  /// 调试用：重置选美大赛。
  void resetComeback() {
    comebackClaimedAt = null;
    notifyListeners();
  }

  void resetContest() {
    contestJoined = false;
    contestJoinedAt = null;
    contestVotes = 0;
    _votesToday = 0;
    _voteDay = '';
    contestFinalRank = null;
    notifyListeners();
  }

  /// 最近一次点击通知带来的 extras（详情页底部展示，录视频时证明参数传到了 App）。
  Map<String, dynamic> lastPushExtras = {};
  DateTime? lastPushExtrasAt;

  /// 喂食：消耗 1 份猫粮，饱食度 +20，得到金币。没有猫粮时返回 false。
  bool feed() {
    if (food <= 0) return false;
    food--;
    fullness = (fullness + 20).clamp(0, maxFullness);
    feedTick++;
    addCoins(feedReward);
    return true;
  }

  void addCoins(int delta) {
    coins += delta;
    lastCoinDelta = delta;
    coinAnimTick++;
    lastCoinAt = DateTime.now();
    notifyListeners();
  }

  void addGems(int delta) {
    gems += delta;
    notifyListeners();
  }

  void addFood(int delta) {
    food += delta;
    notifyListeners();
  }

  /// 不带参数 = 直接喂饱。
  void fillFullness([int? amount]) {
    fullness = amount == null
        ? maxFullness
        : (fullness + amount).clamp(0, maxFullness);
    feedTick++;
    notifyListeners();
  }

  void spendFullness(int n) {
    fullness = (fullness - n).clamp(0, maxFullness);
    notifyListeners();
  }

  void addMail(MailItem m) {
    mails.insert(0, m);
    notifyListeners();
  }

  void claimMail(MailItem m) {
    if (m.claimed) return;
    m.claimed = true;
    if (m.costume != null) unlockCostume(m.costume!, equip: true);
    if (m.reward > 0) {
      addCoins(m.reward);
    } else {
      notifyListeners();
    }
  }

  void setLiveEvent(String? name) {
    liveEventName = name;
    notifyListeners();
  }

  void setVip(bool v) {
    vip = v;
    notifyListeners();
  }

  /// 换装扮（null / 空 = 脱下）。没拥有的装扮会先放进衣柜。
  void setCostume(String? c) {
    if (c == null || c.isEmpty) {
      costume = null;
      notifyListeners();
      return;
    }
    unlockCostume(c, equip: true);
  }

  /// 获得装扮：放进衣柜，标记为“新”；[equip] = 顺便穿上。
  void unlockCostume(String c, {bool equip = false}) {
    if (!ownedCostumes.contains(c)) {
      ownedCostumes.add(c);
      newCostumes.add(c);
    }
    if (equip) costume = c;
    notifyListeners();
  }

  /// 收回装扮（退款时）。正穿着就脱下。
  void removeCostume(String c) {
    ownedCostumes.remove(c);
    newCostumes.remove(c);
    if (costume == c) costume = null;
    notifyListeners();
  }

  void markCostumesSeen() {
    if (newCostumes.isEmpty) return;
    newCostumes.clear();
    notifyListeners();
  }

  void toggleDemoLabels() {
    showDemoLabels = !showDemoLabels;
    notifyListeners();
  }

  void showDemo(PushKind kind, String detail) {
    lastDemoEvent = DemoEvent(kind, detail);
    notifyListeners();
  }

  void log(String line) {
    final t = DateTime.now();
    final ts =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';
    logs.insert(0, '[$ts] $line');
    if (logs.length > 100) logs.removeLast();
    notifyListeners();
  }

  void update(VoidCallback fn) {
    fn();
    notifyListeners();
  }
}
