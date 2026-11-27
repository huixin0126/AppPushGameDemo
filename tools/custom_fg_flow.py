"""自定义消息 · App 在前台：发送后看首页金币 / 邮箱红点变化 → 下拉通知栏（没有通知）→ 打开邮箱看新邮件。

    python tools/custom_fg_flow.py <场景目录> [等待秒数=240]
收到与否看 logcat 里 flutter 的 onCustomMessage / 自定义消息日志。
"""
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import notif_watch as nw  # noqa: E402
import offline_custom_msg_test as t  # noqa: E402


def main(out_dir, wait=240):
    out = Path(out_dir)
    log = []

    def note(s):
        line = f"{time.strftime('%H:%M:%S')} {s}"
        print(line, flush=True)
        log.append(line)

    end = time.time() + wait
    got = False
    while time.time() < end:
        txt = t.adb("logcat", "-d", check=False)
        if "add_coins" in txt or "onCustomMessage" in txt:
            got = True
            break
        time.sleep(1)
    note("收到自定义消息" if got else "超时没收到")
    time.sleep(5)
    t.screenshot(out / "1_home_after.png")
    t.adb("shell", "cmd", "statusbar", "expand-notifications")
    time.sleep(3)
    t.screenshot(out / "2_shade_empty.png")
    note("下拉通知栏：没有通知")
    t.adb("shell", "cmd", "statusbar", "collapse")
    time.sleep(2)
    if t.tap_text("邮箱", timeout=5):
        note("打开邮箱")
        time.sleep(5)
        t.screenshot(out / "3_mailbox.png")
        t.adb("shell", "input", "keyevent", "KEYCODE_BACK")
    nw.finish(out, log)


if __name__ == "__main__":
    main(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 240)
