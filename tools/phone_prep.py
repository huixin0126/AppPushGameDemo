"""手机状态准备（在录屏里可见的操作）。

    python tools/phone_prep.py clear          展开通知栏 → 点“清除” → 收起
    python tools/phone_prep.py foreground     打开 App 停在首页
    python tools/phone_prep.py background     打开 App → 按 Home 退到后台
    python tools/phone_prep.py kill           打开 App → 按“最近任务” → 把 App 卡片往上划掉（进程被杀）
"""
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import offline_custom_msg_test as t  # noqa: E402

PKG = t.PKG


def say(s):
    print(f"{time.strftime('%H:%M:%S')} {s}", flush=True)


def pids():
    return (t.adb("shell", "pidof", PKG, check=False).strip(),
            t.adb("shell", "pidof", PKG + ":remote", check=False).strip())


def clear():
    t.adb("shell", "cmd", "statusbar", "expand-notifications")
    time.sleep(1.5)
    if not t.tap_text("Clear", timeout=3):
        t.adb("shell", "input", "tap", "943", "2148")
    time.sleep(1.2)
    t.adb("shell", "cmd", "statusbar", "collapse")
    time.sleep(0.8)
    say("通知栏已清空")


def foreground():
    t.launch_app()
    time.sleep(4)
    say("App 在前台（首页）")


def background():
    foreground()
    t.adb("shell", "input", "keyevent", "KEYCODE_HOME")
    time.sleep(2)
    a, _ = pids()
    say(f"按 Home，App 退到后台（进程 {a or '无'}）")


def kill():
    foreground()
    t.adb("shell", "input", "keyevent", "KEYCODE_APP_SWITCH")
    time.sleep(2.5)
    t.adb("shell", "input", "swipe", "540", "1300", "540", "150", "250")
    time.sleep(2)
    t.adb("shell", "input", "keyevent", "KEYCODE_HOME")
    time.sleep(2)
    a, b = pids()
    if a or b:  # 划不掉时兜底
        t.adb("shell", "am", "kill", PKG, check=False)
        time.sleep(1)
        a, b = pids()
    say(f"最近任务里划掉 App → 进程：{(a + ' ' + b).strip() or '已结束'}")


if __name__ == "__main__":
    for step in sys.argv[1:]:
        {"clear": clear, "foreground": foreground, "background": background, "kill": kill}[step]()
