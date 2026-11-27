"""应用内消息 · App 不在前台（后台 / 被杀）：发送后等 N 秒看手机有没有任何提示 → 打开 App → 看会不会补弹。

    python tools/inapp_return_flow.py <场景目录> <前缀> [等待秒数=30]
弹窗是否出现看 logcat 里的 onInAppMessageShow。
"""
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import offline_custom_msg_test as t  # noqa: E402


def main(out_dir, prefix, wait=30):
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    lines = []

    def note(s):
        line = f"{time.strftime('%H:%M:%S')} [{prefix}] {s}"
        print(line, flush=True)
        lines.append(line)

    time.sleep(wait)
    t.adb("shell", "cmd", "statusbar", "expand-notifications")
    time.sleep(2.5)
    t.screenshot(out / f"{prefix}_1_shade.png")
    shown = "onInAppMessageShow" in t.adb("logcat", "-d", check=False)
    note(f"App 不在前台 {wait}s：通知栏截图已存；弹窗回调={'有' if shown else '无'}")
    t.adb("shell", "cmd", "statusbar", "collapse")
    time.sleep(1.5)
    t.launch_app()
    note("打开 App")
    end = time.time() + 25
    while time.time() < end:
        if "onInAppMessageShow" in t.adb("logcat", "-d", check=False):
            shown = True
            break
        time.sleep(1)
    time.sleep(3)
    t.screenshot(out / f"{prefix}_2_after_open.png")
    note("打开 App 后：弹窗" + ("出现了（补弹）" if shown else "没有出现"))
    with open(out / "steps.txt", "a", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 30)
