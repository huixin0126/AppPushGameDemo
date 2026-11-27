# 怎么通过 EngageLab 发送通知消息

有两种方式：**控制台**（网页点选，适合录视频的“左边控制台”画面）和 **REST API**（能设置控制台不一定有的字段，比如 style、intent、channel_id）。

字段名都来自 EngageLab 文档《Create push API》（v4），我还没有用真实 key 调用过。

---

## 零、活动用哪种消息推？

**活动内容只放在 App 的活动页，推送只负责“告诉用户 + 带进来”。** 不管用户有没有点到推送，在“活动”里都能看到同样的活动。

| 消息类型 | 什么时候用 | 能触达谁 | 点击后 |
|---|---|---|---|
| **通知消息**（主力） | 活动上线、报名成功、奖励发放、召回 | 所有人，App 关着也能收到 | intent 打开 `petgame://activity/detail?id=…` |
| 应用内消息（补充） | 用户正在玩时弹窗推荐活动 | 只有当时打开 App 的人 | 按钮打开同一个 Deeplink |
| 自定义消息（不用于宣传） | 后台改数据，比如开限时活动 `live_event`、活动结算 `contest_settle` | 只有在线（或上线后补收）的 App | 不显示，App 自己处理 |

主管要求的 7 个场景都用**通知消息**。应用内消息适合作为“已经在 App 里的用户”的补充，不能召回。

## 应用内消息测试：回归礼包「你的猫咪饿了」

回归礼包（`comeback7`）**不在活动列表里**，只给 `inactive_7d` 的玩家推。用户只能从推送进到这个活动。

控制台：推送 → **应用内消息** → 新建

1. 样式：选带图片的模板（图片 + 按钮）。图片上传本地文件 `assets/posters/comeback7.png`；如果要填 URL，就填：
   `https://drive.usercontent.google.com/download?id=1yTuUgjrTbRtsreZVchczv3Lx9pAugMzO&export=view`
2. 标题：`你的猫咪饿了 🐟`。内容：`回来领 200 金币 + 10 份猫粮`
3. 按钮：文字 `去领取`，动作选 **Deeplink**，填 `petgame://activity/detail?id=comeback7`
4. 页面：**不限页面**（Android 上按页面定向很可能不生效）。弹出时机：立即弹出
5. 消失方式：用户手动关闭（录视频时更从容）；关闭按钮打开
6. 目标：先用 Registration ID 发给自己（调试页复制）。正式场景用标签 `inactive_7d`（调试页可以给自己打上）
7. 发送前**把 App 打开并留在前台**：应用内消息只在用户正在用 App 时弹出

预期：App 内弹出海报弹窗 → 点“去领取” → 进入“回归礼包”活动详情 → 点“领取回归礼包”，金币 +200、猫粮 +10（只能领一次；没有 `inactive_7d` 标签时按钮是灰的）；底部出现橙色胶囊“用户点击了弹窗”；返回后活动列表里仍然**看不到**回归礼包。

> 应用内消息不能召回 7 天没上线的人，因为他们根本没打开 App。真正召回要用**通知消息**（场景 4：多行 `style: 2` + `large_icon`，点击进同一个 Deeplink）。应用内消息这条用来演示“用户回来后在 App 里看到活动”。

## 一、控制台发送

1. 登录 EngageLab 控制台，进入 **AppPush**，选择应用（AppKey `5eb4c3f2…`）
2. 新建推送，消息类型选 **通知消息**（不是“自定义消息”）
3. 选择推送目标：
   - 全部用户：`all`
   - 标签：`vip`、`payer`、`new_user`、`inactive_7d`（手机调试页可以给自己打上）
   - 别名：`player_1001`（调试页“设置”）
   - 设备：RegistrationID（调试页点击复制，目前是 `160a3797c8128f6af1b`）
   - 用户分群：控制台里先建分群
4. 填写标题和内容
5. 在 Android 高级设置里，按控制台实际有的项填写：
   - 点击跳转 / intent：填 Deeplink，例如 `petgame://order/detail?id=ORD20261126001`
   - 通知渠道 channel_id：`trade` / `activity` / `marketing`
   - 通知样式：大文本 / 多行 / 大图
   - 附加字段 extras：`order_id` 等
6. 发送，等手机收到通知，点击，确认跳到了对应页面

> **注意：** 用了 intent 跳转，extras 里就**不要再放 `page`**。App 收到点击回调时也会按 `extras.page` 跳一次，两者都填会跳两次。

---

## 二、REST API 发送

**地址：** `POST https://pushapi-sgp.engagelab.com/v4/push`（新加坡）
- 其他数据中心：美国 `pushapi-usva`、德国 `pushapi-defra`、香港 `pushapi-hk`、日本 `pushapi-jpn`、巴西 `pushapi-bra`
- 必须用创建应用时选的数据中心，不确定的话看控制台

**认证：** HTTP Basic，用户名填 AppKey，密码填 Master Secret（在控制台“应用设置”里）。

### 先设置环境变量（只在你自己的终端里设，不要写进代码）

```powershell
$env:ENGAGELAB_APPKEY = "填你的 AppKey"
```

```powershell
$env:ENGAGELAB_MASTER_SECRET = "填你的 Master Secret"
```

### 例子：订单成功通知（场景 2，长文本，点击跳订单详情）

```powershell
$auth = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("$($env:ENGAGELAB_APPKEY):$($env:ENGAGELAB_MASTER_SECRET)"))
$body = @'
{
  "from": "push",
  "to": { "alias": ["player_1001"] },
  "body": {
    "platform": "android",
    "notification": {
      "android": {
        "title": "购买成功",
        "alert": "600 钻石已到账，快去商城看看吧",
        "channel_id": "trade",
        "style": 1,
        "big_text": "订单号：ORD20261126001\n商品：钻石礼包 · 600 钻\n金额：¥30.00\n时间：2026-11-26 09:30\n💎 x600 已到账",
        "intent": { "url": "petgame://order/detail?id=ORD20261126001" },
        "extras": { "order_id": "ORD20261126001", "scene": "order_success" }
      }
    },
    "options": { "time_to_live": 86400 }
  }
}
'@
Invoke-RestMethod -Method Post -Uri "https://pushapi-sgp.engagelab.com/v4/push" -Headers @{ Authorization = "Basic $auth" } -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($body))
```

成功会返回 `{"request_id": ..., "msg_id": "..."}`。失败会返回 `{"error": {"code": ..., "message": ...}}`，常见错误码：27001 认证错误（key 或 secret 填错，或数据中心不对）、21002 缺少参数。

### 常用字段速查（`body.notification.android` 下）

| 字段 | 说明 |
|---|---|
| `title` / `alert` | 标题 / 内容 |
| `channel_id` | 通知渠道：`trade` 交易，`activity` 活动，`marketing` 营销 |
| `style` | `1` 长文本（配 `big_text`）、`2` 多行（配 `inbox`）、`3` 大图（配 `big_pic_path`） |
| `big_text` | 长文本内容，可以用 `\n` 换行 |
| `inbox` | **是对象不是数组**：`{"box0":"🪙 200 金币","box1":"🐟 猫粮 x10"}`，最多 5 行 |
| `big_pic_path` | 大图的网络 URL，jpg/png，≤ 1 MB |
| `large_icon` | 右侧大图标（宠物头像）的网络 URL，≤ 300 KB |
| `small_icon` | 状态栏小图标的网络 URL，≤ 300 KB |
| `intent` | `{"url": "petgame://activity/detail?id=xmas2026"}` |
| `extras` | 自定义参数，App 点击回调里能拿到 |

### 推送目标（`to`）

| 写法 | 含义 |
|---|---|
| `"to": "all"` | 全部用户 |
| `"to": {"registration_id": ["160a3797c8128f6af1b"]}` | 指定设备 |
| `"to": {"alias": ["player_1001"]}` | 指定账号 |
| `"to": {"tag": ["inactive_7d"]}` | 有任意一个标签 |
| `"to": {"tag": ["new_user"], "tag_not": ["payer"]}` | 新用户，且不是付费用户 |
| `"to": {"tag_and": ["vip", "payer"]}` | 同时有这些标签 |
| `"to": {"seg": {"id": "分群ID"}}` | 控制台用户分群 |

### 走 FCM 通道时的图标

放在 `body.options.third_party_channel.fcm` 下：
- `small_icon_uri`：优先级高于 `small_icon`
- `small_icon_color`：小图标颜色
- `large_icon`：大图

---

## App 里可以跳转的页面

| Deeplink | 页面 |
|---|---|
| `petgame://order/list` | 我的订单（可加 `?status=delivered` 直接筛选已到账） |
| `petgame://order/detail?id=ORD20261126001` | 订单详情（预置订单：`ORD20261126001`、`ORD20261126002` 已到账，`ORD20261125007` 已关闭，`ORD20261124003` 已退款） |
| `petgame://activity/detail?id=xmas2026` | 活动详情（还有 `contest2026`、`comeback7`、`first_charge`、`vip_sale`） |
| `petgame://notice/detail?id=v1_2_0` | 公告（还有 `maint_1128`） |
| `gamedemo://app/shop` | 商城 |
| `petgame://wardrobe` | 衣柜（装扮） |
| `gamedemo://app/event` | 活动中心（活动列表 + 公告） |

### 选美大赛（场景 3：报名成功 / 奖励发放）

App 里打开 `petgame://activity/detail?id=contest2026`：立即报名 → 拉票（每天 3 次）→ 结束活动并发奖（演示按钮），奖励以邮件发放，前三名送 🕶️ 酷酷墨镜。

- 报名成功通知：`style: 1`，`big_text` 写报名时间、当前票数和名次，点击进入 contest2026
- 奖励发放通知：`style: 1`，`big_text` 写名次和奖励，点击进入 contest2026（页面上有“去邮箱领奖”按钮）
- 也可以用自定义消息 `{"action":"contest_settle"}` 模拟服务端“活动结束”，App 收到后按当前名次发奖励邮件

### 图片文件（用于 big_pic_path / large_icon / small_icon）

用 `python tools/make_posters.py` 生成，需要上传到公网后填 URL：

| 文件 | 用途 |
|---|---|
| `assets/posters/xmas2026.png` 等 7 张 | 大图 `big_pic_path`（1000×500），文件名就是活动 / 公告 id |
| `assets/icons/large_icon.png` | 宠物头像 `large_icon` |
| `assets/icons/small_icon.png` | 状态栏小图标 `small_icon` / `fcm.small_icon_uri`（白色 + 透明） |

**公网地址（Google Drive，已测试可直接下载）**，也存在 `tools/image_urls.json`：

| 文件 | URL |
|---|---|
| `large_icon.png` | https://drive.usercontent.google.com/download?id=1XdAQwPzJnmWIo8hsIR4vbrKWzZg32LOe&export=view |
| `small_icon.png` | https://drive.usercontent.google.com/download?id=13qL7Qx1lntavpfExygEQd5ljw34f0CxA&export=view |
| `comeback7.png` | https://drive.usercontent.google.com/download?id=1yTuUgjrTbRtsreZVchczv3Lx9pAugMzO&export=view |
| `contest2026.png` | https://drive.usercontent.google.com/download?id=1zUtMjA0a5t0tc3oPEi9J_lexoRzOpYQm&export=view |
| `first_charge.png` | https://drive.usercontent.google.com/download?id=1DA4r-S6NXrrOagkWAbs9nOjyUiq5DpPY&export=view |
| `maint_1128.png` | https://drive.usercontent.google.com/download?id=1itkRpAH_shWUCli0Y-ay0bcVPpPKed4h&export=view |
| `v1_2_0.png` | https://drive.usercontent.google.com/download?id=1svar6zEVUy17-SFA6GDRymhw712TxY-Z&export=view |
| `vip_sale.png` | https://drive.usercontent.google.com/download?id=1gm0iZZpS9vqXP1Qn8MfOXtaxUi7kkYBE&export=view |
| `xmas2026.png` | https://drive.usercontent.google.com/download?id=1M7fzLqEpupXi77zGhXci_0HE3IqbHUFO&export=view |

> 用 `drive.usercontent.google.com/download?id=…&export=view` 这种格式：不跳转，直接返回图片。不要用 Drive 网页上“复制链接”得到的 `drive.google.com/file/d/…/view`，那是网页，不是图片。

### 发放装扮（比如圣诞活动奖励）

装扮会先放进**衣柜**（首页“装扮”按钮出现红点），玩家自己选穿哪件。可用的方式：

| 方式 | 写法 | 效果 |
|---|---|---|
| 自定义消息 | `{"action":"add_costume","value":"🎅"}` | 只放进衣柜 |
| 自定义消息 | `{"action":"set_costume","value":"🧣"}` | 放进衣柜并穿上 |
| 通知点击 → 邮件 | extras：`mail_title`、`mail_reward`、`mail_costume`=`🎅` | 邮箱收到奖励邮件，领取后放进衣柜并穿上 |
| Deeplink 礼包 | `gamedemo://app/mail?gift=圣诞奖励\|500\|🎅` | 同上 |

衣柜里的装扮：🎀 粉色蝴蝶结（默认）、🧣 圣诞围巾、🎅 圣诞老人装、🦌 驯鹿角、🕶️ 酷酷墨镜、🎩 绅士礼帽。不在这个列表里的 emoji 也能发，会显示成“限定装扮”。

> 推送测试请用**预置订单号**。在商城新买的订单只存在内存里，App 被杀后就没了。
