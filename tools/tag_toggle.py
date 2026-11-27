"""在 App 调试页（录屏里可见）切换标签。

    python tools/tag_toggle.py new_user payer      依次点这些标签芯片（点一下 = 打开 / 关闭）
"""
import re
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import offline_custom_msg_test as t  # noqa: E402


def dump():
    t.adb("shell", "uiautomator", "dump", "/sdcard/u.xml", check=False)
    return t.adb("shell", "cat", "/sdcard/u.xml", check=False)


def chip(xml, name):
    m = re.search(rf'content-desc="{re.escape(name)}"[^>]*?selected="(true|false)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml)
    if not m:
        return None
    sel, x1, y1, x2, y2 = m.groups()
    return sel == "true", ((int(x1) + int(x2)) // 2, (int(y1) + int(y2)) // 2)


def main(names):
    t.launch_app()
    time.sleep(3)
    t.adb("shell", "am", "start", "-a", "android.intent.action.VIEW", "-d", "petgame://debug", t.PKG)
    time.sleep(3)
    xml = dump()
    for n in names:
        c = chip(xml, n)
        if not c:
            # 标签区在下面：往上滑一点再找
            t.adb("shell", "input", "swipe", "540", "1600", "540", "900", "300")
            time.sleep(1.5)
            xml = dump()
            c = chip(xml, n)
        if not c:
            print(f"找不到标签 {n}")
            continue
        t.adb("shell", "input", "tap", str(c[1][0]), str(c[1][1]))
        time.sleep(2)
        xml = dump()
        after = chip(xml, n)
        print(f"{time.strftime('%H:%M:%S')} 标签 {n}：{'开' if c[0] else '关'} → {'开' if after and after[0] else '关'}", flush=True)
    sel = re.findall(r'content-desc="(vip|payer|new_user|inactive_7d)"[^>]*?selected="true"', xml)
    print(f"{time.strftime('%H:%M:%S')} 当前标签：{', '.join(sel) or '无'}", flush=True)
    time.sleep(2)


if __name__ == "__main__":
    main(sys.argv[1:])
