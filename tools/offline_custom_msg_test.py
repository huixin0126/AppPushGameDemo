"""自定义消息离线补发实测（自动化）。

流程：读取 RegistrationID → 杀掉 App（force-stop）→ 用 REST API 发自定义消息
      → 等待 N 秒 → 打开 App → 看能不能收到（底部提示条 + 调试页事件日志）→ 截图。

用法（PowerShell）：
    $env:ENGAGELAB_APPKEY = "你的 AppKey"
    $env:ENGAGELAB_MASTER_SECRET = "你的 Master Secret"
    python tools/offline_custom_msg_test.py --ttl default   # 实测 1：不传 time_to_live（默认 86400）
    python tools/offline_custom_msg_test.py --ttl 0         # 实测 2：time_to_live = 0

可选：
    $env:ENGAGELAB_API_HOST  默认 https://pushapi-sgp.engagelab.com（新加坡）；
                             其他数据中心按控制台显示的地址填。
    --wait 180      杀掉 App 后等多少秒再打开（默认 180）
    --rid xxx       手动指定 RegistrationID（默认从调试页自动读取）
    --dry-run       只打印请求体，不发送
凭证只从环境变量读取，不写进代码。
"""
import argparse
import base64
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime
from pathlib import Path

PKG = "com.enterprise.jpushdemo"
ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "recordings"
ADB = os.environ.get("ADB") or str(
    Path(os.environ.get("LOCALAPPDATA", "")) / "Android/Sdk/platform-tools/adb.exe")
DEBUG_BUTTON = "调试 / 设备信息"


def adb(*args, check=True):
    r = subprocess.run([ADB, *args], capture_output=True)
    out = r.stdout.decode("utf-8", "replace")
    if check and r.returncode != 0:
        raise RuntimeError(f"adb {' '.join(args)} 失败：{r.stderr.decode('utf-8', 'replace')}")
    return out


def dump_ui():
    """返回 [(文字, (x, y))]，文字来自 text / content-desc。"""
    adb("shell", "uiautomator", "dump", "/sdcard/_ui.xml", check=False)
    xml = adb("shell", "cat", "/sdcard/_ui.xml", check=False)
    items = []
    for m in re.finditer(r'<node [^>]*?>', xml):
        node = m.group(0)
        texts = [html_unescape(t) for t in re.findall(r'(?:text|content-desc)="([^"]+)"', node)]
        b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
        if not texts or not b:
            continue
        x1, y1, x2, y2 = map(int, b.groups())
        for t in texts:
            items.append((t, ((x1 + x2) // 2, (y1 + y2) // 2)))
    return items


def html_unescape(s):
    import html
    return html.unescape(s)


def tap_text(target, timeout=15):
    end = time.time() + timeout
    while time.time() < end:
        for t, (x, y) in dump_ui():
            if target in t:
                adb("shell", "input", "tap", str(x), str(y))
                return True
        time.sleep(1)
    return False


def launch_app():
    adb("shell", "monkey", "-p", PKG, "-c", "android.intent.category.LAUNCHER", "1")


def screenshot(path):
    data = subprocess.run([ADB, "exec-out", "screencap", "-p"], capture_output=True).stdout
    path.write_bytes(data)


def read_rid():
    # 直接用 Deeplink 打开调试页，不管 App 当前停在哪个页面
    adb("shell", "am", "start", "-W", "-a", "android.intent.action.VIEW",
        "-d", "gamedemo://app/debug", PKG)
    time.sleep(4)
    end = time.time() + 30
    while time.time() < end:
        # Flutter 把整块面板合成一个 content-desc："连接状态\n已连接\nRegistrationID（…）\n160a…"
        blob = "\n".join(t for t, _ in dump_ui())
        m = re.search(r"RegistrationID[^\n]*\n([0-9a-zA-Z]{10,})", blob)
        if m:
            adb("shell", "input", "keyevent", "KEYCODE_BACK")
            return m.group(1)
        time.sleep(2)
    raise RuntimeError("调试页上 RegistrationID 一直是“获取中…”")


def send_custom_message(rid, ttl, tag, dry_run):
    body = {
        "from": "push",
        "to": {"registration_id": [rid]},
        "body": {
            "platform": "android",
            "message": {
                "msg_content": json.dumps({"action": "offline_test", "id": tag}),
                "title": "offline_test",
                "content_type": "text",
                "extras": {"test_id": tag},
            },
        },
        "request_id": tag,
    }
    if ttl != "default":
        body["body"]["options"] = {"time_to_live": int(ttl)}
    print("请求体：", json.dumps(body, ensure_ascii=False))
    if dry_run:
        return None

    key = os.environ.get("ENGAGELAB_APPKEY")
    secret = os.environ.get("ENGAGELAB_MASTER_SECRET")
    if not key or not secret:
        sys.exit("请先设置环境变量 ENGAGELAB_APPKEY 和 ENGAGELAB_MASTER_SECRET")
    host = os.environ.get("ENGAGELAB_API_HOST", "https://pushapi-sgp.engagelab.com").rstrip("/")
    auth = base64.b64encode(f"{key}:{secret}".encode()).decode()
    req = urllib.request.Request(
        f"{host}/v4/push", data=json.dumps(body).encode(), method="POST",
        headers={"Content-Type": "application/json", "Authorization": f"Basic {auth}"})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            resp = r.read().decode()
    except urllib.error.HTTPError as e:
        sys.exit(f"API 返回 HTTP {e.code}：{e.read().decode('utf-8', 'replace')}")
    print("API 返回：", resp)
    return resp


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ttl", default="default", help="default（不传）或秒数，例如 0")
    ap.add_argument("--wait", type=int, default=180)
    ap.add_argument("--rid")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()

    stamp = datetime.now().strftime("%H%M%S")
    tag = f"T{stamp}_ttl{a.ttl}"
    OUT_DIR.mkdir(exist_ok=True)

    rid = a.rid or read_rid()
    print("RegistrationID：", rid)

    print("杀掉 App（force-stop，长连接一起断开）")
    adb("shell", "am", "force-stop", PKG)
    time.sleep(3)
    alive = adb("shell", "pidof", PKG, check=False).strip()
    print("进程状态：", "仍在运行 " + alive if alive else "已停止")

    sent_at = datetime.now()
    resp = send_custom_message(rid, a.ttl, tag, a.dry_run)
    if a.dry_run:
        return
    print(f"{sent_at:%H:%M:%S} 已发送，等待 {a.wait} 秒后打开 App …")
    time.sleep(a.wait)

    opened_at = datetime.now()
    launch_app()
    print(f"{opened_at:%H:%M:%S} 已打开 App，监视 40 秒 …")
    got_banner = False
    end = time.time() + 40
    while time.time() < end:
        if any(tag in t for t, _ in dump_ui()):
            got_banner = True
            screenshot(OUT_DIR / f"offline_{tag}_1_banner.png")
            break
        time.sleep(0.5)

    time.sleep(2)
    tap_text(DEBUG_BUTTON)
    time.sleep(2)
    adb("shell", "input", "swipe", "540", "1800", "540", "600", "300")
    time.sleep(1)
    texts = [t for t, _ in dump_ui()]
    log_lines = [t for t in texts if re.match(r"\[\d\d:\d\d:\d\d\]", t)]
    got_log = any(tag in t for t in log_lines)
    screenshot(OUT_DIR / f"offline_{tag}_2_debuglog.png")

    result = {
        "test_id": tag,
        "time_to_live": "默认（未传，86400）" if a.ttl == "default" else a.ttl,
        "sent_at": f"{sent_at:%H:%M:%S}",
        "opened_at": f"{opened_at:%H:%M:%S}",
        "offline_seconds": a.wait,
        "api_response": resp,
        "banner_seen": got_banner,
        "in_event_log": got_log,
        "received": got_banner or got_log,
        "event_log_head": log_lines[:12],
    }
    (OUT_DIR / f"offline_{tag}_result.json").write_text(
        json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(result, ensure_ascii=False, indent=2))
    print("结论：", "✅ 打开 App 后补收到了" if result["received"] else "❌ 打开 App 后没有收到")


if __name__ == "__main__":
    main()
