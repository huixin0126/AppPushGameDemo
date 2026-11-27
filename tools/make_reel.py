"""把字幕版视频串成一条合集：开头介绍卡 → 每类消息前一张说明卡 → 最后总结表。

    python tools/make_reel.py            合集
    python tools/make_reel.py short|custom|inapp   通知 / 自定义 / 应用内 精简版
输出：recordings/字幕版/推送三种消息对比_合集.mp4
"""
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
D = Path(os.environ["CLIPS"]).resolve() if os.environ.get("CLIPS") else ROOT / "recordings" / "字幕版"  # 片段来源
OUTD = Path(os.environ["REEL_OUT"]).resolve() if os.environ.get("REEL_OUT") else D  # 合集输出
EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
FFMPEG = str(Path(os.environ["LOCALAPPDATA"]) / "Microsoft/WinGet/Packages/Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe/ffmpeg-9.1-full_build/bin/ffmpeg.exe")

CSS = """<meta charset=utf-8><style>
body{margin:0;width:1920px;height:1080px;background:linear-gradient(135deg,#1f2233,#3a2f55);color:#fff;
font-family:'Microsoft YaHei UI','Microsoft YaHei',sans-serif;display:flex;flex-direction:column;justify-content:center;padding:0 140px;box-sizing:border-box}
h1{font-size:76px;margin:0 0 18px} h2{font-size:40px;font-weight:400;color:#c9c3ff;margin:0 0 50px}
.tag{display:inline-block;background:#ff7fa8;border-radius:40px;padding:8px 28px;font-size:30px;font-weight:700;margin-bottom:28px;width:max-content}
table{border-collapse:collapse;font-size:32px;width:100%} th,td{padding:18px 22px;border-bottom:1px solid #ffffff30;text-align:left}
th{color:#c9c3ff;font-weight:700} .ok{color:#6ee7a0;font-weight:700} .no{color:#ff8a8a;font-weight:700}
ul{font-size:38px;line-height:1.9;margin:0;padding-left:44px} li b{color:#ffd36e}
</style>"""

CARDS = {
    "c0": f"""{CSS}<div class=tag>EngageLab AppPush · 实测演示</div><h1>三种推送消息，有什么区别？</h1>
<h2>Demo：喵喵小屋（Android 测试机） · 左边是发送端，右边是手机</h2>
<table><tr><th>消息类型</th><th>用户看到什么</th><th>App 关闭时</th><th>适合做什么</th></tr>
<tr><td>通知消息</td><td>系统通知栏</td><td class=ok>能收到（经 FCM / 厂商通道）</td><td>召回、活动上线、订单提醒</td></tr>
<tr><td>自定义消息</td><td>什么都不显示，App 自己处理</td><td class=no>收不到，打开 App 后才处理</td><td>后台改数据、发奖励</td></tr>
<tr><td>应用内消息</td><td>App 里的弹窗 / 横幅</td><td class=no>不弹出，用户回到 App 时才弹</td><td>正在玩的用户：活动、礼包</td></tr></table>""",
    "c1": f"""{CSS}<div class=tag>第一部分 · 控制台操作</div><h1>通知消息：App 状态 × 下发策略</h1><h2>同一条通知（点击跳活动详情页），在控制台发送</h2>
<ul><li>① App 在前台　② App 在后台（默认策略）</li><li>App 被杀时，比较三种下发策略：<b>③ 系统通道优先（默认）</b>　<b>④ 仅 EngageLab 通道</b>　<b>⑤ EngageLab 优先，离线走系统通道</b></li>
<li>系统通道 = FCM（海外有 Google 服务）/ 手机厂商通道（国内华为、小米、OPPO、vivo 等）</li></ul>""",
    "c2": f"""{CSS}<div class=tag>第二部分</div><h1>自定义消息</h1><h2>不进通知栏，把数据交给 App 自己处理</h2>
<ul><li><b>App 在前台</b>：发“加 500 金币 + 一封邮件”，用户看到什么？</li>
<li><b>手机离线</b>（杀 App + 飞行模式）→ 2 分钟后联网：保留 <b>默认 1 天</b> 和 <b>0（不保留）</b> 有什么区别？</li></ul>""",
    "c3": f"""{CSS}<div class=tag>第三部分</div><h1>应用内消息</h1><h2>在 App 里弹窗，不进系统通知栏</h2>
<ul><li>模板：回归礼包海报 → 点击进入活动页 → 领取</li><li>HTML：圣诞开宝箱 → 奖励放进邮箱 → 领取</li>
<li>发送时 App <b>在后台 / 被杀</b>：会怎样？</li></ul>""",
    "c9": f"""{CSS}<div class=tag>总结</div><h1>实测结果</h1>
<table><tr><th>测试</th><th>结果</th></tr>
<tr><td>通知 · App 在前台 / 后台</td><td class=ok>√ 1~2 秒收到，点击跳到活动详情</td></tr>
<tr><td>通知 · App 被杀 · 系统通道优先 / EngageLab 优先</td><td class=ok>√ 经 FCM 照样收到，点击后 App 冷启动并跳转</td></tr>
<tr><td>通知 · App 被杀 · 仅 EngageLab 通道</td><td class=no>× 收不到，打开 App 后才补发 → 召回要靠 FCM / 厂商通道</td></tr>
<tr><td>自定义消息 · 离线保留 1 天</td><td class=ok>√ 联网后补发，打开 App 收到</td></tr>
<tr><td>自定义消息 · 离线保留 0</td><td class=no>× 离线期间发的消息直接丢弃</td></tr>
<tr><td>自定义消息 · App 在前台</td><td class=ok>√ 金币、邮箱直接变化，通知栏没有任何提示</td></tr>
<tr><td>应用内消息 · 模板 / HTML</td><td class=ok>√ 使用中立刻弹出，点击跳转、领奖都正常</td></tr>
<tr><td>应用内消息 · App 在后台 / 被杀</td><td>不提示，用户回到 App 时才弹出</td></tr></table>""",
}
CARDS["n9"] = f"""{CSS}<div class=tag>总结</div><h1>通知下发策略对比（App 被杀时）</h1>
<table><tr><th>下发策略</th><th>App 被杀时</th><th>实际通道</th></tr>
<tr><td>③ 系统通道优先（默认）</td><td class=ok>√ 1 秒内收到</td><td>FCM</td></tr>
<tr><td>④ 仅 EngageLab 通道</td><td class=no>× 收不到，打开 App 后才补发</td><td>EngageLab 长连接</td></tr>
<tr><td>⑤ EngageLab 优先，离线走系统通道</td><td class=ok>√ 1 秒内收到</td><td>FCM（自动切换）</td></tr></table>
<h2 style="margin-top:40px">App 在前台 / 后台时三种策略都能马上收到。要召回已关掉 App 的用户，必须接入 FCM 和手机厂商通道</h2>"""
CARDS["m9"] = f"""{CSS}<div class=tag>总结</div><h1>自定义消息：离线保留时长对比</h1>
<table><tr><th>离线保留时长</th><th>手机离线期间发送</th><th>手机联网 + 打开 App 后</th></tr>
<tr><td>默认 1 天（86400 秒）</td><td>用户看不到任何提示</td><td class=ok>√ 补发，App 收到并处理</td></tr>
<tr><td>0（不保留）</td><td>用户看不到任何提示</td><td class=no>× 直接丢弃，再也收不到</td></tr></table>
<h2 style="margin-top:40px">自定义消息不进通知栏，由 App 自己处理（发奖励、改数据）。<br>重要的消息不要设 0；只对“当下在线才有意义”的消息设 0</h2>"""
CARDS["i9"] = f"""{CSS}<div class=tag>总结</div><h1>应用内消息：模板 vs HTML</h1>
<table><tr><th>类型</th><th>实测内容</th><th>结果</th></tr>
<tr><td>模板（纯图片）</td><td>回归礼包海报 → 点击进活动页 → 领取</td><td class=ok>√ 立刻弹出，跳转、领取正常</td></tr>
<tr><td>HTML</td><td>圣诞开宝箱 → 奖励进邮箱 → 领取</td><td class=ok>√ 可做互动页面，领奖正常</td></tr>
<tr><td>App 在后台 / 被杀时发送</td><td>手机没有任何提示，通知栏也没有</td><td>用户回到 App 时才弹出</td></tr></table>
<h2 style="margin-top:40px">不打扰没在用 App 的人，等用户回来再展示；要把人叫回来请用通知消息。<br>模板：配置简单，适合海报 / 公告；HTML：可做开宝箱等互动玩法</h2>"""
CARDS["t0"] = f"""{CSS}<div class=tag>第四部分 · 运营推送场景</div><h1>推送给谁？推送目标对比</h1><h2>同一台手机，在 App 调试页打开 / 关闭标签，控制台按不同目标发送</h2>
<ul><li><b>广播 all</b>：节日活动上线（演示只发给测试机）</li><li><b>别名 alias</b>：玩家付款 / 报名后，后台按玩家账号推送（购买成功、报名成功）</li><li><b>标签 tag</b>：7 天未登录召回</li>
<li><b>标签交集 + 补集</b>：新人首充（新用户 且 没付费）　<b>标签交集</b>：VIP 折扣（vip 且 付费）</li><li><b>用户分群</b>：控制台按标签建分群再推送</li></ul>"""
CARDS["t9"] = f"""{CSS}<div class=tag>总结</div><h1>推送目标怎么选</h1>
<table style="font-size:28px"><tr><th>推送目标</th><th>实测场景</th><th>适合</th></tr>
<tr><td>广播 all</td><td>圣诞活动上线（大图）</td><td>所有人都要知道：新版本、停服维护、节日活动</td></tr>
<tr><td>Registration ID</td><td>前面所有演示</td><td>测试、客服排查某一台设备</td></tr>
<tr><td>别名 alias</td><td>购买成功、报名成功</td><td>玩家操作后由后台触发：订单到账、报名确认、奖励发放（后台只知道账号）</td></tr>
<tr><td>标签 tag（并集）</td><td>7 天未登录召回</td><td>一类人：召回、新手引导</td></tr>
<tr><td>标签交集</td><td>VIP 折扣（vip + payer）</td><td>多个条件同时满足的精准人群</td></tr>
<tr><td>标签补集</td><td>首充礼包（排除 payer）</td><td>排除已转化的人；付费后再发直接没有目标</td></tr>
<tr><td>用户分群</td><td>VIP 付费玩家分群</td><td>运营在控制台圈人，规则随时改，不用改 App</td></tr></table>
<h2 style="margin-top:30px;font-size:30px">注意：经 EngageLab 通道送达时大段文本正常显示（场景 2）；经 FCM 送达时大段文本 / 收件箱样式不生效（场景 3、4）</h2>"""
SECS = {"m9": 9, "i9": 9, "c0": 7, "c1": 5, "c2": 6, "c3": 6, "c9": 10, "n9": 9, "t0": 7, "t9": 11}
NOTIF = ["1_通知_App在前台", "2_通知_App在后台", "3_通知_App被杀_系统通道优先",
         "4_通知_App被杀_仅EngageLab通道", "5_通知_App被杀_EngageLab优先"]
CUSTOM = ["c2", "10_自定义消息_App在前台", "6_自定义消息_控制台_默认保留1天", "7_自定义消息_控制台_TTL0", "m9"]
INAPP = ["c3", "8_应用内消息_模板海报", "9_应用内消息_HTML开宝箱", "11_应用内消息_App在后台和被杀", "i9"]
TARGET = ["t0", "场景1_节日活动上线_大图", "场景2_购买成功_alias", "场景3_报名成功_alias", "场景4_回归召回_tag",
          "场景5_首充礼包_tag交集补集", "场景6_VIP折扣_tag交集", "场景7_用户分群", "t9"]
ORDER = ["c0", "c1", *NOTIF, "n9", "12_通知渠道_channel_id",
         *CUSTOM, *INAPP, "c9"]
SHORT = ["c1", *NOTIF, "n9", "12_通知渠道_channel_id"]
# 精简合集：每类挑代表性的片段
OVERVIEW = ["c0", "c1", "3_通知_App被杀_系统通道优先", "4_通知_App被杀_仅EngageLab通道", "n9", "12_通知渠道_channel_id",
            "c2", "10_自定义消息_App在前台",
            "c3", "8_应用内消息_模板海报", "11_应用内消息_App在后台和被杀", "c9"]
SCENES = ["t0", "场景1_节日活动上线_大图", "场景2_购买成功_alias", "场景4_回归召回_tag",
          "场景5_首充礼包_tag交集补集", "场景7_用户分群", "t9"]


def main(order=None, name="推送三种消息对比_合集"):
    order = order or ORDER
    tmp = Path(tempfile.mkdtemp())
    clips = []
    for k in order:
        if k in CARDS:
            html = tmp / f"{k}.html"
            html.write_text(CARDS[k], encoding="utf-8")
            png = tmp / f"{k}.png"
            subprocess.run([EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--window-size=1920,1080",
                            f"--screenshot={png}", html.as_uri()], capture_output=True, timeout=60)
            mp4 = tmp / f"{k}.mp4"
            subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-loop", "1", "-i", str(png), "-t", str(SECS[k]),
                            "-vf", "fps=15,scale=1920:1080,format=yuv420p", "-c:v", "libx264", "-preset", "veryfast",
                            "-crf", "20", str(mp4)])
            (OUTD / f"卡片_{k}.png").write_bytes(png.read_bytes()) if not os.environ.get("REEL_OUT") else None
            clips.append(mp4)
        else:
            clips.append(D / f"{k}.mp4")
    lst = tmp / "list.txt"
    lst.write_text("".join(f"file '{c.as_posix()}'\n" for c in clips), encoding="utf-8")
    out = OUTD / f"{name}.mp4"
    r = subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", str(lst),
                        "-vf", "fps=15,scale=1920:1080,format=yuv420p", "-c:v", "libx264", "-preset", "veryfast",
                        "-crf", "23", "-movflags", "+faststart", str(out)],
                       capture_output=True, text=True, encoding="utf-8", errors="replace")
    print(r.stderr[-800:] if r.returncode else f"已生成 {out}")


if __name__ == "__main__":
    import sys
    if sys.argv[1:2] == ["short"]:
        main(SHORT, "通知消息_App状态与下发策略对比_精简版")
    elif sys.argv[1:2] == ["custom"]:
        main(CUSTOM, "自定义消息_离线保留时长对比_精简版")
    elif sys.argv[1:2] == ["inapp"]:
        main(INAPP, "应用内消息_模板与HTML对比_精简版")
    elif sys.argv[1:2] == ["overview"]:
        SECS.update({"c0": 6, "c2": 4, "c3": 4, "c9": 8, "n9": 7})
        main(OVERVIEW, "1_推送三种消息对比_合集")
    elif sys.argv[1:2] == ["scenes"]:
        SECS.update({"t0": 6, "t9": 9})
        main(SCENES, "2_运营场景与推送目标_合集")
    elif sys.argv[1:2] == ["target"]:
        main(TARGET, "推送目标与运营场景_合集")
    else:
        main()
