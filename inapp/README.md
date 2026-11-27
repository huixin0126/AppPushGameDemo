# 应用内消息 · HTML 开宝箱页

文件：[treasure_box.html](treasure_box.html)。对应视频镜头 4、测试用例 I-03。

## 流程

1. 弹窗里三个礼盒上下浮动，用户点其中一个。
2. 礼盒晃动 1 秒后打开，爆出金币和星星，显示奖励“圣诞围巾装扮 + 500 金币”，提示“奖励会放进邮箱”。
3. 用户点任意一个按钮，弹窗关闭，App 打开对应页面，同时往邮箱里放一封“圣诞宝箱奖励”邮件。
4. 用户在邮箱点“领取”：金币 +500，咪咪围上 🧣。

| 按钮（打开礼盒后才出现） | 发给 SDK 的消息 | 效果 |
|---|---|---|
| 去邮箱领取 → | `MTPushSdk.openDeeplink(e, "gamedemo://app/mail?gift=…")` | 打开邮箱页，能看到刚到的奖励邮件 |
| 稍后再领 | `MTPushSdk.openDeeplink(e, "gamedemo://app/event?gift=…")` | 打开活动页；邮箱红点 +1，奖励邮件已经在邮箱里 |

两个按钮都会上报一次点击，App 都会收到 `onInAppMessageClick`，底部弹出橙色胶囊“用户点击了弹窗 · 奖励已放进邮箱”。

没打开礼盒就想关掉时，用 SDK 自带的关闭按钮（控制台里开启），不会上报点击，也就不会发邮件。

## 控制台怎么发

1. 推送 → **应用内消息** → 新建。
2. 消息内容切到 **HTML 编辑**，把 `treasure_box.html` 的全部内容粘贴进去。页面没有引用任何外部图片、脚本或字体。
   控制台限制 HTML 不超过 **6KB**。当前文件 5101 字节（UTF-8），以后修改时注意别超限。
3. 基础设置：页面 = **不限页面**（Android 上按页面定向很可能不生效）；弹出时机 = 立即弹出，或者停留 3 秒后弹出。
4. 高级设置：
   - 消失方式：建议“用户手动关闭”。默认是 30 秒后自动消失，录视频时不够从容。
   - 关闭按钮：开启（没打开礼盒时用来关掉弹窗）。
   - 附加参数：**不用填**（实测 HTML 应用内消息的 extras 到 App 时是 null，奖励改由 Deeplink 带过去，见下方“奖励邮件”）。不要填 `reward_coins`，否则点按钮金币就直接到账了。
5. 目标人群 = Registration ID（调试页复制），发送。
6. 手机保持 App 在前台。

## 奖励邮件

奖励写在页面 `<script>` 的 `GIFT` 里，格式是 `邮件标题|金币|装扮`：

```js
var GIFT="?gift="+encodeURIComponent("圣诞宝箱奖励|500|🧣");
```

两个按钮打开的 Deeplink 都带上这个参数，例如 `gamedemo://app/mail?gift=…`。App 在 `main.dart` 的 `onGenerateRoute` 里解析：先往邮箱放一封奖励邮件，再打开 `mail` 或 `event` 页面。改奖励只要改这一行。

为什么不用别的办法（都实测过）：

- 控制台附加参数：HTML 应用内消息到 App 时 `extras` 是 null。
- 在 `<head>` 里写 meta，由 App 读取 SDK 下载的 HTML 文件：App 去读时，SDK 已经把文件删了。
- 点击回调 `onInAppMessageClick`：只有消息 ID 和控制台的点击配置，看不出点了哪个按钮。

不认识的 Deeplink 路径（如 `gamedemo://app/abc`）会回到首页，不会报错。

## 本地预览

浏览器直接打开 `treasure_box.html` 即可。没有 SDK 时，点按钮会在页面底部显示“[预览] {...}”，不会真的跳转。

## JS 接口说明

控制台发 HTML 应用内消息时，会往页面 `<head>` 里注入一个官方脚本 `MTPushSdk`（手机日志里能看到）：
`MTPushSdk.openDeeplink(event, url)`、`MTPushSdk.openUrl(event, url)`、`MTPushSdk.close(event)`、`MTPushSdk.askPushPermission(event)`。
页面优先调用它；没有时退回下面的底层接口。

官方文档没有写 HTML 模式下怎么跳转和关闭。以下是从 App 实际打包的 EngageLab Android SDK 5.5.3 里查到的（`WebInAppWrapper` 注入的 `WebInterface`）：

- 页面里有全局对象 `EngageLab`，方法 `postMessage(String json)`。
- SDK 读取 json 里的 `type`（数字）和 `action`（字符串）：
  - `type` 1 或 2：打开 `action` 里的链接或 Deeplink
  - `type` 4：推送权限提示
  - `type` 3 或 5：不跳转
- 无论哪种 `type`，SDK 之后都会上报点击、关闭弹窗。

iOS SDK 的接口没有核对过。做 iOS 时需要另外确认。
