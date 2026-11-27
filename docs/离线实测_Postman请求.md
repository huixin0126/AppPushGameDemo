# 自定义消息离线实测：Postman 请求

**Postman 设置**
- Method：`POST`
- URL：`https://pushapi-sgp.engagelab.com/v4/push`
- Authorization：Basic Auth，Username 填 AppKey，Password 填 Master Secret
- Body：raw → JSON

## 测试 2：API 发送，`time_to_live = 0`

```json
{
  "from": "push",
  "to": { "registration_id": ["160a3797c8128f6af1b"] },
  "body": {
    "platform": "android",
    "message": {
      "msg_content": "猫咪饿了（测试2 · API · TTL=0）",
      "title": "offline_test2"
    },
    "options": { "time_to_live": 0 }
  },
  "request_id": "offline-test2-ttl0"
}
```

和你原来那份的区别：
- `notification` 改成 `message`：自定义消息用 `message`，`notification` 是通知消息，两者不能同时出现
- `alert` 改成 `msg_content`
- RegistrationID 改成当前这台手机的 `160a3797c8128f6af1b`。原来的 `1a0018970ab0a3a682f` 不是这台手机
- `time_to_live` 改成 `0`

## 测试 2b（对照组，建议做）：API 发送，不写 `time_to_live`

只改两处：删掉 `"options": { "time_to_live": 0 }` 这一行（前一行末尾的逗号也要删），`msg_content` 改成 `"猫咪饿了（测试2b · API · 默认TTL）"`。

作用：如果测试 2 收不到、2b 收得到，就能证明区别来自 TTL，而不是“控制台发”和“API 发”的区别。

## 测试 3（可选）：只走 EngageLab 自己的通道，不走 FCM

在测试 2 的 `options` 里加上 `"third_party_channel": { "distribution_new": "mtpush" }`。

作用：测试 1 里消息是通过 **FCM** 送达的（日志里 `platform: 8`）。FCM 可能会在后台唤醒 App，这会掩盖 TTL 的效果。加了这一项，就只测 EngageLab 长连接本身的离线保留。

## 每次测试的步骤

```powershell
python tools/offline_watch.py kill test2_api_ttl0
```

然后在 Postman 点 Send，记下时间，等 2～3 分钟，再运行：

```powershell
python tools/offline_watch.py check test2_api_ttl0
```

结果保存在 `recordings/offline_test2_api_ttl0/`，里面有录屏、截图和系统日志时间线。做 2b 或 3 时，把名字换成 `test2b_api_default` 或 `test3_mtpush_ttl0`。
