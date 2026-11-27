"""通知消息录屏：等通知到达 → 展开通知栏截图 → 点击通知 → 截落地页 → 停止电脑录屏。

    python tools/notif_watch.py <输出目录> <通知标题关键字> [等待秒数=300]

前提：已经用 desk_rec.py start 开始录屏，App 已杀掉（或在后台 / 前台，按场景）。
"""
import os
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import offline_custom_msg_test as t  # noqa: E402

PKG = t.PKG


def notif_keys():
    """当前通知栏里本 App 的通知 key（只认新出现的，旧通知不算）。"""
    out = t.adb("shell", "dumpsys", "notification", "--noredact", check=False)
    import re
    # 当前显示中的通知是 NotificationRecord(0x..: pkg=... id=...)；StatusBarNotification(...) 是历史记录
    # id 对 EngageLab 通知都是 0，要连 tag（消息 ID）一起比较
    return set(re.findall(rf"NotificationRecord\(0x[0-9a-f]+: pkg={re.escape(PKG)} user=\S+ id=(-?\d+ tag=\S+)", out))


def main(out_dir, key, wait=300):
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    log = []

    def note(s):
        line = f"{time.strftime('%H:%M:%S')} {s}"
        print(line, flush=True)
        log.append(line)

    old = notif_keys() if wait > 0 else set()
    t0 = time.time()
    while wait <= 0 or time.time() - t0 < wait:
        if wait <= 0:
            break
        if notif_keys() - old:
            break
        time.sleep(1)
    else:
        note("等待超时，没收到通知")
        return finish(out, log)
    note("通知到达（系统通知栏）")
    time.sleep(2)
    t.adb("shell", "cmd", "statusbar", "expand-notifications")
    time.sleep(2)
    t.screenshot(out / "1_notification.png")
    note("已展开通知栏并截图")
    time.sleep(2)
    if os.environ.get("EXPAND_NOTIF"):  # 点通知右边的 ⌄ 展开长文本 / 收件箱样式，停 4 秒给观众看
        t.adb("shell", "input", "tap", "970", "433")
        time.sleep(4)
        t.screenshot(out / "1b_expanded.png")
        note("展开通知看完整内容")
    if not t.tap_text(key, timeout=10):
        note(f"通知栏里找不到“{key}”，没点到")
        return finish(out, log)
    note("点击了通知")
    time.sleep(7)
    top = [s for s, _ in t.dump_ui()][:3]
    note("落地页：" + " / ".join(x.replace("\n", " | ")[:60] for x in top))
    t.screenshot(out / "2_landing.png")
    time.sleep(3)
    finish(out, log)


def finish(out, log):
    (out / "steps.txt").write_text("\n".join(log), encoding="utf-8")
    time.sleep(2)
    import os
    if os.environ.get("KEEP_REC"):  # 录屏由调用方自己停（控制台场景最后还要看推送记录）
        return
    tmp = Path(os.environ["TEMP"])
    if (tmp / "phone_rec_state.json").exists():
        subprocess.run([sys.executable, str(Path(__file__).parent / "phone_rec.py"), "stop"])
    if (tmp / "desk_rec_state.json").exists():
        subprocess.run([sys.executable, str(Path(__file__).parent / "desk_rec.py"), "stop"])


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 300)
