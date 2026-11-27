/// 运营推送场景用的演示数据：订单、活动、公告。
///
/// 真实游戏里详情页会拿 Deeplink 里的 id 去服务端查；Demo 没有后端，
/// 所以预置几条固定 id 的数据，推送脚本发的就是这些 id。
/// 在商城里“购买”也会生成新订单（见 GameState.addOrder）。
library;

/// 订单状态：待支付 → 已付款（发货中）→ 已到账 →（申请退款）→ 退款中 → 已退款；
/// 待支付 →（取消 / 超时）→ 已关闭。
/// 真实游戏里“已付款”和“已到账”之间是服务端发货，发货成功后才推“购买成功，xx 已到账”。
enum OrderStatus {
  unpaid('待支付', '💳'),
  paid('已付款', '⏳'),
  delivered('已到账', '✅'),
  refunding('退款中', '🔄'),
  closed('已关闭', '✖️'),
  refunded('已退款', '↩️');

  const OrderStatus(this.label, this.icon);
  final String label;
  final String icon;
}

class Order {
  Order({
    required this.id,
    required this.item,
    required this.icon,
    required this.amount,
    required this.price,
    required this.createdAt,
    this.sku = '',
    this.status = OrderStatus.delivered,
    this.paidAt,
    this.deliveredAt,
    this.closedAt,
    this.refundRequestedAt,
    this.refundedAt,
    this.note,
  });

  final String id;
  final String item;
  final String icon;

  /// 到账内容，例如“💎 x600”。
  final String amount;
  final String price;
  final String createdAt;

  /// 商品编号（商城购买的订单到账时按它发货）。
  final String sku;

  OrderStatus status;
  String? paidAt;
  String? deliveredAt;
  String? closedAt;
  String? refundRequestedAt;
  String? refundedAt;

  /// 备注，例如关闭 / 退款原因。
  String? note;

  String get time => createdAt;
}

class Activity {
  const Activity({
    required this.id,
    required this.name,
    required this.icon,
    required this.period,
    required this.desc,
    required this.rewards,
    this.upcoming = false,
    this.audience,
    this.listed = true,
  });

  final String id;
  final String name;
  final String icon;
  final String period;
  final String desc;
  final List<String> rewards;

  /// 还没开始（活动列表显示“即将开始”）。
  final bool upcoming;

  /// 面向的人群（列表角标），null = 所有人。和推送的 tag 对应。
  final String? audience;

  /// 是否显示在活动列表。false = 只能从推送 / Deeplink 进入（定向活动，比如回归礼包）。
  final bool listed;
}

class Notice {
  const Notice({
    required this.id,
    required this.title,
    required this.icon,
    required this.time,
    required this.body,
  });

  final String id;
  final String title;
  final String icon;
  final String time;
  final String body;
}

/// 装扮：推送 / 邮件 / 商城发的装扮都进“衣柜”，玩家自己选择穿哪件。
class Costume {
  const Costume({
    required this.emoji,
    required this.name,
    required this.source,
    this.limited = false,
  });

  final String emoji;
  final String name;

  /// 获取方式（没拥有时显示）。
  final String source;
  final bool limited;
}

/// 选美大赛的其他参赛宠物（演示用固定票数）。
class Contestant {
  const Contestant(this.name, this.icon, this.votes);
  final String name;
  final String icon;
  final int votes;
}

class Catalog {
  Catalog._();

  /// 预置订单（推送脚本里“订单成功”用 ORD20261126001 / 002，App 被杀也不会丢）。
  static final orders = <Order>[
    Order(
      id: 'ORD20261124003',
      item: 'VIP 月卡',
      icon: '👑',
      amount: '宠物戴上小皇冠 + 每日 🐟 x5',
      price: '¥30.00',
      createdAt: '2026-11-24 10:12',
      paidAt: '2026-11-24 10:12',
      deliveredAt: '2026-11-24 10:12',
      refundRequestedAt: '2026-11-24 18:30',
      refundedAt: '2026-11-24 18:40',
      status: OrderStatus.refunded,
      note: '玩家申请退款，已原路退回',
    ),
    Order(
      id: 'ORD20261125007',
      item: '圣诞装扮通行证',
      icon: '🧣',
      amount: '圣诞围巾装扮 + 每日 💎 x100',
      price: '¥68.00',
      createdAt: '2026-11-25 20:10',
      closedAt: '2026-11-25 20:40',
      status: OrderStatus.closed,
      note: '超过 30 分钟未支付，订单自动关闭',
    ),
    Order(
      id: 'ORD20261126001',
      item: '钻石礼包 · 600 钻',
      icon: '💎',
      amount: '💎 x600',
      price: '¥30.00',
      createdAt: '2026-11-26 09:30',
      paidAt: '2026-11-26 09:30',
      deliveredAt: '2026-11-26 09:30',
    ),
    Order(
      id: 'ORD20261126002',
      item: '新手礼包',
      icon: '🎁',
      amount: '💎 x300 + 🐟 x30',
      price: '¥30.00',
      createdAt: '2026-11-26 10:05',
      paidAt: '2026-11-26 10:05',
      deliveredAt: '2026-11-26 10:05',
    ),
  ];

  static const activities = <Activity>[
    Activity(
      id: 'xmas2026',
      name: '圣诞限定宠物上线',
      icon: '🎄',
      period: '12-20 ~ 12-31',
      desc: '圣诞驯鹿猫限时登场！每日登录领雪花，集齐 7 片雪花兑换限定宠物“驯鹿咪”。',
      rewards: ['限定宠物 驯鹿咪', '圣诞围巾装扮 🧣', '🪙 1000'],
      upcoming: true,
    ),
    Activity(
      id: 'contest2026',
      name: '萌宠选美大赛',
      icon: '🏆',
      period: '11-25 ~ 12-05',
      desc: '带上你的宠物参赛，按票数排名发奖。报名后每天可以拉票 3 次，每次 +30 票。'
          '活动结束后奖励发到邮箱，前三名额外获得限定装扮“酷酷墨镜”。',
      rewards: ['🥇 冠军 🪙500 + 🕶️ 酷酷墨镜', '🥈🥉 第 2–3 名 🪙200 + 🕶️ 酷酷墨镜', '参与奖 🪙50'],
    ),
    Activity(
      id: 'comeback7',
      name: '回归礼包',
      icon: '🐟',
      period: '长期',
      desc: '7 天没上线的铲屎官专属：回来就能领 200 金币和 10 份猫粮，咪咪等你好久了。',
      rewards: ['🪙 200', '🐟 x10'],
      audience: '回归专属',
      listed: false, // 只发给 inactive_7d：从 EngageLab 推送（应用内消息 / 通知）进入
    ),
    Activity(
      id: 'first_charge',
      name: '首充礼包',
      icon: '🎁',
      period: '新玩家 7 天内',
      desc: '首次充值任意金额，额外赠送双倍钻石和限定头像框。',
      rewards: ['双倍钻石', '限定头像框', '🐟 x30'],
      audience: '新人专享',
    ),
    Activity(
      id: 'vip_sale',
      name: 'VIP 专属折扣',
      icon: '👑',
      period: '本周',
      desc: 'VIP 玩家本周商城全场 7 折，圣诞装扮通行证仅需 ¥48。',
      rewards: ['全场 7 折', '通行证 ¥48'],
      audience: 'VIP 专属',
    ),
  ];

  static const notices = <Notice>[
    Notice(
      id: 'v1_2_0',
      title: '新版本 1.2.0 上线',
      icon: '🆕',
      time: '2026-11-26',
      body: '· 新增宠物“驯鹿咪”\n· 新增好友互访，可以给好友的宠物喂食\n· 修复了部分机型喂食动画卡顿的问题\n\n更新后登录即可领取 💎 x50 补偿。',
    ),
    Notice(
      id: 'maint_1128',
      title: '11 月 28 日停服维护公告',
      icon: '🛠️',
      time: '2026-11-28 02:00 ~ 06:00',
      body: '为提升服务器稳定性，喵喵小屋将于 11 月 28 日 02:00 - 06:00 停服维护。\n维护期间无法登录，维护结束后全服发放 🪙 300 补偿。',
    ),
  ];

  static const costumes = <Costume>[
    Costume(emoji: '🎀', name: '粉色蝴蝶结', source: '新手默认拥有'),
    Costume(emoji: '🧣', name: '圣诞围巾', source: '圣诞活动 / 圣诞装扮通行证', limited: true),
    Costume(emoji: '🎅', name: '圣诞老人装', source: '圣诞活动奖励（推送发放）', limited: true),
    Costume(emoji: '🦌', name: '驯鹿角', source: '集齐 7 片雪花兑换', limited: true),
    Costume(emoji: '🕶️', name: '酷酷墨镜', source: '萌宠选美大赛前三名奖励'),
    Costume(emoji: '🎩', name: '绅士礼帽', source: '商城即将上架'),
  ];

  static const contestants = <Contestant>[
    Contestant('雪球', '🐶', 120),
    Contestant('布丁', '🐰', 85),
    Contestant('团子', '🐹', 60),
    Contestant('奶糖', '🐼', 40),
  ];

  static Costume? costume(String? emoji) =>
      _find(costumes, (c) => c.emoji, emoji);

  static Activity? activity(String? id) => _find(activities, (a) => a.id, id);
  static Notice? notice(String? id) => _find(notices, (n) => n.id, id);
  static Order? order(String? id) => _find(orders, (o) => o.id, id);

  static T? _find<T>(List<T> list, String Function(T) key, String? id) {
    for (final e in list) {
      if (key(e) == id) return e;
    }
    return null;
  }
}
