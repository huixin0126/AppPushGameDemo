"""应用内消息录屏：App 在前台等弹窗 → 截图 → 点击弹窗 → 落地页 → （可选）点领取 → 停止手机录屏。

    python tools/inapp_flow.py <场景目录> [点击后要点的按钮文字] [等待秒数=180]

弹窗是否出现看 logcat 里的 onInAppMessageShow。
"""
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import notif_watch as nw  # noqa: E402
import offline_custom_msg_test as t  # noqa: E402


def logcat_has(word):
    return word in t.adb("logcat", "-d", "-s", "flutter:I", check=False)


TAP = (540, 300)


def main(out_dir, then_tap=None, wait=180):
    out = Path(out_dir)
    log = []

    def note(s):
        line = f"{time.strftime('%H:%M:%S')} {s}"
        print(line, flush=True)
        log.append(line)

    t.adb("logcat", "-c", check=False)
    end = time.time() + wait
    shown = False
    while time.time() < end:
        if logcat_has("onInAppMessageShow"):
            shown = True
            break
        time.sleep(1)
    if not shown:
        note("等待超时，没有弹出应用内消息")
        return nw.finish(out, log)
    note("应用内消息弹出（onInAppMessageShow）")
    time.sleep(2.5)
    t.screenshot(out / "1_popup.png")
    # 模板“纯图片”是顶部横幅（实测 y≈100~510），HTML 是居中弹窗：坐标由参数给
    t.adb("shell", "input", "tap", str(TAP[0]), str(TAP[1]))
    note("点击了弹窗")
    time.sleep(3)
    t.screenshot(out / "1b_after_popup_tap.png")
    if logcat_has("onInAppMessageClick"):
        note("App 收到 onInAppMessageClick")
    time.sleep(4)
    top = [s for s, _ in t.dump_ui()][:3]
    note("落地页：" + " / ".join(x.replace("\n", " | ")[:60] for x in top))
    t.screenshot(out / "2_landing.png")
    # then_tap 可以用 | 分隔多个按钮，按顺序点
    for i, label in enumerate((then_tap or "").split("|")):
        if not label:
            continue
        if label.startswith("@"):  # @x,y：按坐标点（WebView 里的按钮 uiautomator 读不到）
            x, y = label[1:].split(",")
            time.sleep(1.5)
            t.adb("shell", "input", "tap", x, y)
            note(f"点击坐标 ({x},{y})")
            time.sleep(4)
            t.screenshot(out / f"{3 + i}_after_{i + 1}.png")
            continue
        for _ in range(3):
            if t.tap_text(label, timeout=3):
                note(f"点击了“{label}”")
                time.sleep(3)
                t.screenshot(out / f"{3 + i}_after_{i + 1}.png")
                break
            t.adb("shell", "input", "swipe", "540", "1800", "540", "900", "300")
        else:
            note(f"页面上找不到“{label}”")
            break
    time.sleep(3)
    nw.finish(out, log)


if __name__ == "__main__":
    if len(sys.argv) > 4:
        TAP = tuple(int(v) for v in sys.argv[4].split(","))
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] else None,
         int(sys.argv[3]) if len(sys.argv) > 3 else 180)
