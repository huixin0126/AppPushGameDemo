# 喵喵小屋 · EngageLab AppPush 演示 App

用来录制“左边 EngageLab 控制台 / 右边手机投屏”演示视频的 Flutter 项目。
萌宠养成题材：首页养一只猫“咪咪”，点击喂食（消耗猫粮、涨饱食度、得金币），饱食度会随时间慢慢下降。
演示三种消息：**通知消息**（叫回来）、**自定义消息**（悄悄变）、**应用内消息**（促成交）。

## 1. 首次配置（只需做一次）

| 步骤 | 文件 | 要改什么 |
|---|---|---|
| 1 | `android/app/google-services.json` | 放入你们自己 Firebase 项目的 json（本仓库不含） |
| 2 | `android/app/build.gradle.kts` | `applicationId` 改成 json 里的 `package_name`（也必须和 EngageLab 控制台里的包名一致） |
| 3 | `android/app/build.gradle.kts` | `ENGAGELAB_PRIVATES_APPKEY` 改成控制台里的 AppKey |
| 4 | `lib/push/push_service.dart` | （做 iOS 时）`iosAppKey` |
| 5 | EngageLab 控制台 | 应用设置里上传 FCM 凭证（Firebase 服务账号 json） |

然后运行：

```bash
flutter pub get
flutter run
```

**验证 FCM**：进入 App 右上角 ⚙️ 调试页 → 事件日志出现 `onPlatformToken ... platform=8 (FCM ✅)` 即成功。
然后把 App 从后台划掉，在控制台发一条通知，看锁屏能否收到。

> 如果 Gradle 编译报错发生在 `flutter_plugin_engagelab` 模块里（插件的 build.gradle 比较老），
> 把 `android/settings.gradle.kts` 里的 `com.android.application` 版本降到 8.x（如 `8.7.3`）再试。

## 2. 控制台发送速查（照着录视频）

推送目标建议用调试页里的 **RegistrationID**（点击复制）。

### ① 通知消息：召回 + 直达活动页
- 控制台：推送 → 创建推送 → 通知消息
- 标题：`🐱 咪咪饿了，快回来看看它！`　内容：`萌宠选美大赛今晚开赛，回来领 200 金币`
- 附加字段（extras）：`page` = `event`，`reward_coins` = `200`（可选，点击后送 200 金币）
- 录法：**先把 App 划掉** → 发送 → 锁屏出现通知 → 点击 → 直接进入活动页

### ② 自定义消息：App 内数据实时变化，没有系统通知
- 控制台：推送 → 自定义消息，内容填 JSON：

| 效果 | 内容 |
|---|---|
| 金币 +500 飘字 | `{"action":"add_coins","amount":500}` |
| 猫粮 +10 | `{"action":"add_food","amount":10}` |
| 直接喂饱（宠物跳一下、冒爱心） | `{"action":"feed_full"}` |
| 邮箱红点 +1 | `{"action":"new_mail","title":"好友 Luna 送你金币","from":"Luna","reward":200}` |
| 首页出现限时活动横幅 | `{"action":"live_event","name":"双倍金币 · 30 分钟"}` |
| 关闭活动 | `{"action":"live_event","name":""}` |
| 开通 VIP（宠物戴小皇冠） | `{"action":"set_vip","value":true}` |
| 换装扮（圣诞围巾） | `{"action":"set_costume","value":"🧣"}`（value 为空 = 脱掉） |
| 一次多个动作 | `[{"action":"add_coins","amount":500},{"action":"new_mail","title":"补偿","from":"系统"}]` |

- 也兼容方案文档里的简写：`{"type":"coin","amount":500}`，type 可以是 `coin` / `gem` / `food` / `full` / `mail` / `event` / `vip` / `costume`，其余字段同上
- 录法：App 保持在前台 → 发送 → 通知栏**什么都没有**，但金币跳动、红点出现

### ③ 应用内消息：在用户活跃时弹出礼包
- 控制台：推送 → 创建应用内消息（只能在控制台发，SDK ≥ 4.5.0）
- 模板：选 插屏 / 横幅 / 全屏，填图片和文案“限时礼包 6 折”
- HTML：切换到 HTML 编辑，做开宝箱之类的互动页
- 点击动作选 **Open Deeplink**：`gamedemo://app/shop`（打开商城），或 `gamedemo://app/event`
- 弹出时机：立即弹出，或“停留 N 秒后弹出”
- 页面限制：iOS 可以按页面名 `home` / `mail` / `event` / `shop` 限制；Android 上 Flutter 只有一个 Activity，
  建议先选“不限页面”。“指定页面路径”是否能区分 Flutter 页面请实测。

### ④（可选）分群推送
调试页勾选标签（`vip`、`churn_7d` 等）→ 控制台选“标签”作为推送目标 → 只有带这个标签的手机收到。

## 3. 录制小贴士
- 投屏：`scrcpy`（Android），把窗口放到屏幕右侧
- 调试页可以开关“演示标签”：收到消息时，底部会弹出彩色胶囊，标明是哪种消息
  （蓝 = 通知，绿 = 自定义，橙 = 应用内）
- 调试页里有“本地模拟”按钮，可以在没网的时候预演动画
- 录屏前把 AppKey 和 RegistrationID 打码

## 4. 代码结构

```
lib/
  main.dart               路由（/ /mail /event /shop /debug）+ iOS 页面上报
  push/push_service.dart  EngageLab 初始化、事件分发、自定义消息协议、跳转
  game/game_state.dart    金币 / 猫粮 / 饱食度 / 邮件 / 装扮等游戏状态
  pages/                  首页、邮箱、活动、商城、调试页
  widgets/common.dart     资源栏、宠物形象、飘字动画、演示标签等组件
```

在浏览器里预览界面（不含推送）：`flutter run -d chrome`
