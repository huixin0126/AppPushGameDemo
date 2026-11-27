"""场景 2 / 3 的玩家操作（录屏里可见）：先在 App 里操作，再由控制台（模拟游戏后台）推送。

    python tools/scene_flow.py buy      打开商城 → 买“一小袋钻石 ¥6” → 支付 → 读订单号 → 按 Home
    python tools/scene_flow.py signup   打开选美大赛 → 立即报名 → 按 Home

注意：Demo 的订单 / 报名状态只在内存里，App 被杀会重置，所以操作完退到后台，不要划掉。
"""
import re
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import offline_custom_msg_test as t  # noqa: E402


def say(s):
    print(f"{time.strftime('%H:%M:%S')} {s}", flush=True)


def tap_exact(label, timeout=10, swipe=False):
    end = time.time() + timeout
    while time.time() < end:
        for s, (x, y) in t.dump_ui():
            if s.strip() == label:
                t.adb("shell", "input", "tap", str(x), str(y))
                return True
        if swipe:
            t.adb("shell", "input", "swipe", "540", "1700", "540", "900", "400")
        time.sleep(1)
    return False


def open_link(url):
    t.adb("shell", "am", "start", "-a", "android.intent.action.VIEW", "-d", url, t.PKG)


def buy():
    open_link("petgame://shop")
    time.sleep(3)
    say("打开商城")
    t.adb("shell", "input", "tap", "921", "988")  # 一小袋钻石的 ¥6 按钮（Flutter 把文字合并进容器，按坐标点）
    time.sleep(2)
    say("点“一小袋钻石 ¥6” → 弹出支付")
    if not t.tap_text("支付 ¥6", timeout=6):
        return say("找不到支付按钮")
    time.sleep(1.5)
    order = None
    for s, _ in t.dump_ui():
        m = re.search(r"ORD\d{11}", s)
        if m:
            order = m.group(0)
    say(f"支付成功，正在发货… 订单号 {order}")
    time.sleep(4)
    t.adb("shell", "input", "keyevent", "KEYCODE_HOME")
    time.sleep(1.5)
    say("玩家按 Home 离开 App（App 在后台）")
    print("ORDER=" + str(order))


def signup():
    open_link("petgame://activity/detail?id=contest2026")
    time.sleep(3)
    say("打开选美大赛活动页")
    for _ in range(3):  # 滑到底，“立即报名”按钮位置固定
        t.adb("shell", "input", "swipe", "540", "1700", "540", "700", "300")
        time.sleep(0.8)
    t.adb("shell", "input", "tap", "539", "1021")
    time.sleep(2.5)
    say("点“立即报名” → 报名成功")
    time.sleep(3)
    t.adb("shell", "input", "keyevent", "KEYCODE_HOME")
    time.sleep(1.5)
    say("玩家按 Home 离开 App（App 在后台）")


if __name__ == "__main__":
    {"buy": buy, "signup": signup}[sys.argv[1]]()
