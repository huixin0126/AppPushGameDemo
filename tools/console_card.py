"""控制台场景的左侧画面：把“发送预览”的内容渲染成一张卡片（内置浏览器窗格太窄，截图看不清）。

    python tools/console_card.py <场景目录> <HH:MM:SS 发送时间> <标题> "字段=值" "字段=值" ...
输出 left/<时间戳>_console.png（时间戳 = 今天该时刻），之前再放一张同内容的“填写中”卡片在录屏开始处。
"""
import html
import subprocess
import sys
import tempfile
import time
from datetime import datetime
from pathlib import Path

EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"


def card(title, rows, status, color):
    e = html.escape
    trs = "".join(f"<tr><td class=k>{e(k)}</td><td>{e(v)}</td></tr>" for k, v in rows)
    return f"""<!doctype html><meta charset=utf-8><style>
body{{margin:0;width:1350px;height:1080px;background:#f4f5fa;font-family:'Microsoft YaHei UI',sans-serif}}
.top{{height:70px;background:#1f2233;color:#fff;display:flex;align-items:center;padding:0 36px;font-size:26px;font-weight:700}}
.top span{{color:#8f95ff;margin-right:14px}}
.box{{margin:40px;background:#fff;border-radius:16px;box-shadow:0 6px 24px rgba(0,0,0,.08);padding:36px 44px}}
h1{{margin:0 0 6px;font-size:34px;color:#1f2233}} .sub{{color:#888;font-size:20px;margin-bottom:24px}}
table{{border-collapse:collapse;width:100%;font-size:23px}} td{{padding:12px 8px;border-bottom:1px solid #eee;word-break:break-all;color:#222}}
.k{{width:230px;color:#777}}
.st{{margin-top:28px;display:inline-block;padding:12px 26px;border-radius:30px;font-size:26px;font-weight:700;color:#fff;background:{color}}}
</style><div class=top><span>EngageLab</span>AppPush 控制台 · aurora</div>
<div class=box><h1>{e(title)}</h1><div class=sub>控制台“发送预览”内容（自动化操作，内置浏览器）</div>
<table>{trs}</table><div class=st>{e(status)}</div></div>"""


def shoot(html_text, out):
    with tempfile.TemporaryDirectory() as d:
        src = Path(d) / "c.html"
        src.write_text(html_text, encoding="utf-8")
        subprocess.run([EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                        "--window-size=1350,1080", f"--screenshot={out}", src.as_uri()],
                       capture_output=True, timeout=60)


def main():
    d = Path(sys.argv[1]).resolve()
    hhmmss, title = sys.argv[2], sys.argv[3]
    rows = [tuple(a.split("=", 1)) for a in sys.argv[4:]]
    (d / "left").mkdir(parents=True, exist_ok=True)
    sent = datetime.combine(datetime.now().date(),
                            datetime.strptime(hhmmss, "%H:%M:%S").time()).timestamp()
    t0 = float((d / "phone_t0.txt").read_text())
    shoot(card(title, rows, "填写中 · 发送预览", "#8f95ff"), d / "left" / f"{t0:.2f}_console_fill.png")
    shoot(card(title, rows, f"✔ 推送成功 · {hhmmss}", "#27ae60"), d / "left" / f"{sent:.2f}_console_sent.png")
    print("ok")


if __name__ == "__main__":
    main()
