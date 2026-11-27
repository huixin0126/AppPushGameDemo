"""通知渠道 channel_id 测试（手机侧，录屏里可见）。

    python tools/channel_flow.py show                 打开 App 的“通知类别”页停 5 秒（展示 交易 / 活动 / 营销 三个渠道）
    python tools/channel_flow.py toggle marketing off 打开某个渠道的设置页，关掉 / 打开它
    python tools/channel_flow.py watch <目录> <前缀> <条数> [等待秒数=600]
        等 App 的新通知：每来一条，打印标题 + 所属渠道 + 渠道重要性，下拉通知栏截图
    python tools/channel_flow.py check <目录> <前缀> [秒数=40]
        在这段时间内记录有没有新通知（关掉渠道后验证“收不到”）
"""
import re
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import offline_custom_msg_test as t  # noqa: E402

PKG = t.PKG
NAMES = {"trade": "交易通知", "activity": "活动通知", "marketing": "营销通知"}


def say(s, log=None):
    line = f"{time.strftime('%H:%M:%S')} {s}"
    print(line, flush=True)
    if log is not None:
        log.append(line)


def records():
    """当前显示中的本 App 通知：{key: (标题, 渠道)}。"""
    out = t.adb("shell", "dumpsys", "notification", "--noredact", check=False)
    res = {}
    for blk in out.split("NotificationRecord(")[1:]:
        head = blk.split("\n", 1)[0]
        if f"pkg={PKG} " not in head or "GROUP_SUMMARY" in head:  # 系统自动生成的分组摘要不算
            continue
        m = re.search(r"id=(-?\d+ tag=\S+)", head)
        if not m:
            continue
        body = blk[:6000]
        ch = re.search(r"channel=([^\s,)]+)", body)
        title = re.search(r"android\.title=\S+ \((.*?)\)\s*$", body, re.M)
        res[m.group(1)] = (title.group(1) if title else "?", ch.group(1) if ch else "?")
    return res


def importance(ch):
    out = t.adb("shell", "dumpsys", "notification", check=False)
    m = re.search(rf"NotificationChannel\{{mId='{ch}'.*?mImportance=(\d+)", out)
    return int(m.group(1)) if m else None


def open_channel(ch):
    t.adb("shell", "am", "force-stop", "com.android.settings")
    t.adb("shell", "am", "start", "-a", "android.settings.CHANNEL_NOTIFICATION_SETTINGS",
          "--es", "android.provider.extra.APP_PACKAGE", PKG, "--es", "android.provider.extra.CHANNEL_ID", ch)
    time.sleep(2.5)


def show():
    t.adb("shell", "am", "force-stop", "com.android.settings")
    t.adb("shell", "am", "start", "-a", "android.settings.APP_NOTIFICATION_SETTINGS",
          "--es", "android.provider.extra.APP_PACKAGE", PKG)
    time.sleep(2.5)
    t.tap_text("Notification categories", timeout=4)
    time.sleep(1.5)
    imp = {c: importance(c) for c in NAMES}
    say("通知类别：" + "，".join(f"{NAMES[c]} {c}（重要性 {imp[c]}）" for c in NAMES))
    time.sleep(5)
    t.adb("shell", "input", "keyevent", "KEYCODE_HOME")


def toggle(ch, want):
    open_channel(ch)
    before = importance(ch)
    on = before not in (0, None)
    if on != (want == "on"):
        for s, (x, y) in t.dump_ui():
            if s == "Allow notifications" and x > 800:
                t.adb("shell", "input", "tap", str(x), str(y))
                break
        time.sleep(2)
    after = importance(ch)
    say(f"系统设置：{NAMES.get(ch, ch)} {ch} → {'打开' if after else '关闭'}（重要性 {before} → {after}）")
    time.sleep(3)
    t.adb("shell", "input", "keyevent", "KEYCODE_HOME")
    time.sleep(1)


def shade_shot(path):
    t.adb("shell", "cmd", "statusbar", "expand-notifications")
    time.sleep(2.5)
    t.screenshot(path)
    time.sleep(1.5)
    t.adb("shell", "cmd", "statusbar", "collapse")


def watch(out_dir, prefix, n, wait=600):
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    log = []
    seen = set(records())
    got = 0
    end = time.time() + wait
    while got < n and time.time() < end:
        new = {k: v for k, v in records().items() if k not in seen}
        for k, (title, ch) in new.items():
            seen.add(k)
            got += 1
            say(f"收到通知 {got}/{n}：「{title}」→ 渠道 {ch}（{NAMES.get(ch, '不是我们建的渠道')}，重要性 {importance(ch)}）", log)
            time.sleep(3)  # 让横幅弹完
            shade_shot(out / f"{prefix}_{got}.png")
        time.sleep(1)
    if got < n:
        say(f"等待结束：只收到 {got}/{n} 条", log)
    with open(out / "steps.txt", "a", encoding="utf-8") as f:
        f.write("\n".join(log) + "\n")


def check(out_dir, prefix, secs=40):
    out = Path(out_dir)
    seen = set(records())
    log = []
    say(f"观察 {secs} 秒，看有没有新通知…", log)
    end = time.time() + secs
    new = {}
    while time.time() < end:
        new = {k: v for k, v in records().items() if k not in seen}
        if new:
            break
        time.sleep(1)
    if new:
        for title, ch in new.values():
            say(f"收到：「{title}」→ 渠道 {ch}", log)
    else:
        say("没有新通知（被系统拦掉，通知栏里也没有）", log)
    shade_shot(out / f"{prefix}.png")
    with open(out / "steps.txt", "a", encoding="utf-8") as f:
        f.write("\n".join(log) + "\n")


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "show":
        show()
    elif cmd == "toggle":
        toggle(sys.argv[2], sys.argv[3])
    elif cmd == "watch":
        watch(sys.argv[2], sys.argv[3], int(sys.argv[4]), int(sys.argv[5]) if len(sys.argv) > 5 else 600)
    elif cmd == "check":
        check(sys.argv[2], sys.argv[3], int(sys.argv[4]) if len(sys.argv) > 4 else 40)
