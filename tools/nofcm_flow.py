"""通知消息：App 被杀 + 不走 FCM（distribution_new = mtpush）。

    python tools/nofcm_flow.py <场景目录> <通知标题关键字> [等待秒数=60]

1. 等 N 秒，看通知栏有没有新通知（预期：没有，因为 App 被杀后 EngageLab 长连接断了）
2. 打开 App（长连接恢复）→ 等通知出现（离线消息补发）
3. 展开通知栏截图 → 点击 → 截落地页 → 停止手机录屏
"""
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import notif_watch as nw  # noqa: E402
import offline_custom_msg_test as t  # noqa: E402


def main(out_dir, key, wait=60):
    out = Path(out_dir)
    log = []

    def note(s):
        line = f"{time.strftime('%H:%M:%S')} {s}"
        print(line, flush=True)
        log.append(line)

    old = nw.notif_keys()
    end = time.time() + wait
    got = False
    while time.time() < end:
        if nw.notif_keys() - old:
            got = True
            break
        time.sleep(1)
    pid = t.adb("shell", "pidof", t.PKG, check=False).strip()
    note(f"App 被杀期间 {wait}s 内：{'收到了通知' if got else '没有收到通知'}；App 进程：{pid or '无'}")
    t.screenshot(out / "1_killed_nothing.png")
    if not got:
        t.launch_app()
        note("打开 App（EngageLab 长连接恢复）")
        end = time.time() + 90
        while time.time() < end:
            if nw.notif_keys() - old:
                got = True
                break
            time.sleep(1)
        note("打开 App 后收到通知（离线消息补发）" if got else "打开 App 后 90s 内仍没收到通知")
        if got:
            time.sleep(1)
            t.adb("shell", "input", "keyevent", "KEYCODE_HOME")
    if got:
        time.sleep(2)
        t.adb("shell", "cmd", "statusbar", "expand-notifications")
        time.sleep(2)
        t.screenshot(out / "2_notification.png")
        if t.tap_text(key, timeout=10):
            note("点击了通知")
            time.sleep(7)
            top = [s for s, _ in t.dump_ui()][:3]
            note("落地页：" + " / ".join(x.replace("\n", " | ")[:60] for x in top))
            t.screenshot(out / "3_landing.png")
    nw.finish(out, log)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 60)
