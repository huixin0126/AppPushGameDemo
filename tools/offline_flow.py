"""自定义消息离线实测（发送后的部分）：等 N 秒 → 关飞行模式 → 等联网 → 打开 App → 调试页截日志 → 停止手机录屏。

    python tools/offline_flow.py <场景目录> <消息内容关键字> [离线等待秒数=120]
前提：App 已杀、飞行模式已开、phone_rec 已开始、消息已发出。
"""
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import notif_watch as nw  # noqa: E402
import offline_custom_msg_test as t  # noqa: E402


def main(out_dir, key, wait=120):
    out = Path(out_dir)
    log = []

    def note(s):
        line = f"{time.strftime('%H:%M:%S')} {s}"
        print(line, flush=True)
        log.append(line)

    note(f"手机离线（飞行模式），App 已被杀，等待 {wait}s")
    time.sleep(wait)
    t.adb("logcat", "-c", check=False)
    t.adb("shell", "cmd", "connectivity", "airplane-mode", "disable")
    note("关闭飞行模式")
    for _ in range(30):
        r = subprocess.run([t.ADB, "shell", "ping", "-c", "1", "-W", "2", "8.8.8.8"], capture_output=True)
        if r.returncode == 0:
            break
        time.sleep(1)
    note("手机已联网")
    time.sleep(15)
    pid = t.adb("shell", "pidof", t.PKG, check=False).strip()
    note("联网 15 秒后 App 进程：" + (f"{pid}（被 FCM 唤醒 = 消息已补发到手机）" if pid else "无（没有消息补发）"))
    t.launch_app()
    note("打开 App")
    time.sleep(6)
    t.adb("shell", "am", "start", "-a", "android.intent.action.VIEW", "-d", "gamedemo://app/debug", t.PKG)
    time.sleep(3)
    for _ in range(3):
        t.adb("shell", "input", "swipe", "540", "2000", "540", "400", "300")
    time.sleep(2)
    t.screenshot(out / "debug_log.png")
    lc = t.adb("logcat", "-d", "-s", "flutter:I", check=False)
    got = "onCustomMessage" in lc and key in lc
    note(f"App 收到 onCustomMessage“{key}”：{'✅ 是' if got else '❌ 否'}")
    time.sleep(4)
    nw.finish(out, log)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 120)
