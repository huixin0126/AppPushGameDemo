"""把字幕版视频串成一条合集：开头介绍卡 → 每类消息前一张说明卡 → 最后总结表。

    python tools/make_reel.py
输出：recordings/字幕版/推送三种消息对比_合集.mp4
"""
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
D = ROOT / "recordings" / "字幕版"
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
<tr><td>应用内消息</td><td>App 里的弹窗 / 横幅</td><td class=no>不弹出</td><td>正在玩的用户：活动、礼包</td></tr></table>""",
    "c1": f"""{CSS}<div class=tag>第一部分 · 控制台操作</div><h1>通知消息：App 状态 × 下发策略</h1><h2>同一条通知（点击跳活动详情页），在控制台发送</h2>
<ul><li>① App 在前台　② App 在后台（默认策略）</li><li>App 被杀时，比较三种下发策略：<b>③ 系统通道优先（默认）</b>　<b>④ 仅 EngageLab 通道</b>　<b>⑤ EngageLab 优先，离线走系统通道</b></li>
<li>系统通道 = FCM（海外有 Google 服务）/ 手机厂商通道（国内华为、小米、OPPO、vivo 等）</li></ul>""",
    "c2": f"""{CSS}<div class=tag>第二部分</div><h1>自定义消息 · 离线保留时长</h1><h2>手机先杀 App + 开飞行模式（真正离线）→ 发送 → 等 2 分钟 → 联网 → 打开 App</h2>
<ul><li>保留 <b>默认 1 天</b>：联网后补发吗？</li><li>保留 <b>0（不保留）</b>：联网后还能收到吗？</li></ul>""",
    "c3": f"""{CSS}<div class=tag>第三部分</div><h1>应用内消息</h1><h2>只在用户正在使用 App 时弹出，不进系统通知栏</h2>
<ul><li>模板：回归礼包海报 → 点击进入活动页 → 领取</li><li>HTML：圣诞开宝箱 → 奖励放进邮箱 → 领取</li></ul>""",
    "c9": f"""{CSS}<div class=tag>总结</div><h1>实测结果</h1>
<table><tr><th>测试</th><th>结果</th></tr>
<tr><td>通知 · App 在前台 / 后台</td><td class=ok>√ 1~2 秒收到，点击跳到活动详情</td></tr>
<tr><td>通知 · App 被杀 · 系统通道优先 / EngageLab 优先</td><td class=ok>√ 经 FCM 照样收到，点击后 App 冷启动并跳转</td></tr>
<tr><td>通知 · App 被杀 · 仅 EngageLab 通道</td><td class=no>× 收不到，打开 App 后才补发 → 召回要靠 FCM / 厂商通道</td></tr>
<tr><td>自定义消息 · 离线保留 1 天</td><td class=ok>√ 联网后补发，打开 App 收到</td></tr>
<tr><td>自定义消息 · 离线保留 0</td><td class=no>× 离线期间发的消息直接丢弃</td></tr>
<tr><td>应用内消息 · 模板 / HTML</td><td class=ok>√ 使用中立刻弹出，点击跳转、领奖都正常</td></tr></table>""",
}
CARDS["n9"] = f"""{CSS}<div class=tag>总结</div><h1>通知下发策略对比（App 被杀时）</h1>
<table><tr><th>下发策略</th><th>App 被杀时</th><th>实际通道</th></tr>
<tr><td>③ 系统通道优先（默认）</td><td class=ok>√ 1 秒内收到</td><td>FCM</td></tr>
<tr><td>④ 仅 EngageLab 通道</td><td class=no>× 收不到，打开 App 后才补发</td><td>EngageLab 长连接</td></tr>
<tr><td>⑤ EngageLab 优先，离线走系统通道</td><td class=ok>√ 1 秒内收到</td><td>FCM（自动切换）</td></tr></table>
<h2 style="margin-top:40px">App 在前台 / 后台时三种策略都能马上收到。要召回已关掉 App 的用户，必须接入 FCM 和手机厂商通道</h2>"""
SECS = {"c0": 7, "c1": 5, "c2": 5, "c3": 5, "c9": 9, "n9": 9}
NOTIF = ["1_通知_App在前台", "2_通知_App在后台", "3_通知_App被杀_系统通道优先",
         "4_通知_App被杀_仅EngageLab通道", "5_通知_App被杀_EngageLab优先"]
ORDER = ["c0", "c1", *NOTIF, "n9",
         "c2", "6_自定义消息_控制台_默认保留1天", "7_自定义消息_控制台_TTL0",
         "c3", "8_应用内消息_模板海报", "9_应用内消息_HTML开宝箱", "c9"]
SHORT = ["c1", *NOTIF, "n9"]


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
            (D / f"卡片_{k}.png").write_bytes(png.read_bytes())
            clips.append(mp4)
        else:
            clips.append(D / f"{k}.mp4")
    lst = tmp / "list.txt"
    lst.write_text("".join(f"file '{c.as_posix()}'\n" for c in clips), encoding="utf-8")
    out = D / f"{name}.mp4"
    r = subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", str(lst),
                        "-vf", "fps=15,scale=1920:1080,format=yuv420p", "-c:v", "libx264", "-preset", "veryfast",
                        "-crf", "23", "-movflags", "+faststart", str(out)],
                       capture_output=True, text=True, encoding="utf-8", errors="replace")
    print(r.stderr[-800:] if r.returncode else f"已生成 {out}")


if __name__ == "__main__":
    import sys
    if sys.argv[1:2] == ["short"]:
        main(SHORT, "通知消息_App状态与下发策略对比_精简版")
    else:
        main()
