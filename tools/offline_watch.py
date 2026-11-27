"""自定义消息离线实测：杀 App + 录屏 + 截图 + 系统日志时间线（消息由你从控制台 / Postman 发）。

用法（PowerShell，在项目根目录）：
    python tools/offline_watch.py kill  test2_api_ttl0
        → 回到桌面并杀掉 App（和手动“划掉”效果一样：不是 force-stop，FCM 仍可唤醒），清空系统日志
    （这时去 Postman / 控制台发送，记下发送时间，等几分钟）
    python tools/offline_watch.py check test2_api_ttl0
        → 开始录屏 → 打开 App → 等消息 → 进调试页截日志 → 停止录屏
          → 存到 recordings/offline_<名字>/：screen.mp4、1_home.png、2_debug_log.png、logcat_timeline.txt

时间线里要看的：
    Killing ... remove task                         App 被杀
    Start proc ... for broadcast FirebaseInstanceIdReceiver   FCM 在后台唤醒了进程（消息已到手机）
    START u0 ... LAUNCHER                           用户打开 App
    调试页日志 onCustomMessage                       App 代码真正处理消息的时间
"""
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import offline_custom_msg_test as t  # 复用 adb / dump_ui / screenshot  # noqa: E402

PKG = t.PKG
ROOT = Path(__file__).resolve().parent.parent


def pids():
    a = t.adb("shell", "pidof", PKG, check=False).strip()
    b = t.adb("shell", "pidof", PKG + ":remote", check=False).strip()
    return a, b


def kill():
    t.adb("shell", "input", "keyevent", "KEYCODE_HOME")
    time.sleep(1)
    t.adb("shell", "am", "kill", PKG, check=False)  # 只杀后台进程，不进入 stopped 状态
    time.sleep(2)
    a, b = pids()
    if a or b:
        # 有前台服务时 am kill 杀不掉，退回到“划掉最近任务”的效果
        for p in (a + " " + b).split():
            t.adb("shell", "run-as", PKG, "kill", p, check=False)
        time.sleep(2)
        a, b = pids()
    t.adb("logcat", "-c", check=False)
    print(f"{time.strftime('%H:%M:%S')} App 已杀掉" if not (a or b)
          else f"⚠️ 还有进程：{a} {b}，请在最近任务里手动划掉")
    print("现在去发送消息，记下发送时间。等几分钟后运行 check。")


def check(name):
    out = ROOT / "recordings" / f"offline_{name}"
    out.mkdir(parents=True, exist_ok=True)
    a, b = pids()
    print(f"打开前进程：主进程={a or '无'}  remote={b or '无'}"
          + ("（FCM 已在后台唤醒）" if a else ""))

    rec = subprocess.Popen([t.ADB, "shell", "screenrecord", "--time-limit", "40",
                            "/sdcard/_offline.mp4"])
    time.sleep(1.5)
    opened = time.strftime("%H:%M:%S")
    t.launch_app()
    print(f"{opened} 已打开 App")
    time.sleep(6)
    t.screenshot(out / "1_home.png")
    t.adb("shell", "am", "start", "-a", "android.intent.action.VIEW",
          "-d", "gamedemo://app/debug", PKG)
    time.sleep(2.5)
    for _ in range(3):
        t.adb("shell", "input", "swipe", "540", "2000", "540", "400", "300")
    time.sleep(2)
    t.screenshot(out / "2_debug_log.png")
    time.sleep(3)
    t.adb("shell", "pkill", "-INT", "screenrecord", check=False)
    rec.wait(timeout=60)
    time.sleep(1)
    subprocess.run([t.ADB, "pull", "/sdcard/_offline.mp4", str(out / "screen.mp4")],
                   capture_output=True)

    log = t.adb("logcat", "-d", "-v", "time", check=False)
    lines = [l for l in log.splitlines() if PKG in l and any(
        k in l for k in ("Killing", "Start proc", "START u0"))]
    (out / "logcat_timeline.txt").write_text(
        f"打开 App：{opened}\n打开前进程：{a or '无'} / {b or '无'}\n\n" + "\n".join(lines),
        encoding="utf-8")
    print("\n".join(l[:150] for l in lines))
    print(f"\n已保存到 {out}")


if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] not in ("kill", "check"):
        sys.exit(__doc__)
    kill() if sys.argv[1] == "kill" else check(sys.argv[2])
