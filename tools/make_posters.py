"""生成活动海报、宠物头像、通知小图标（PNG）。

用法：python tools/make_posters.py
输出：assets/posters/<id>.png（App 里显示 + 推送 big_pic_path 用同一张）
      assets/icons/large_icon.png（宠物头像，推送 large_icon）
      assets/icons/small_icon.png（白色单色小图标，推送 small_icon）
做法：每张图写成一个 HTML，用 Edge 无头模式截图。改文案改下面的 POSTERS 就行。
"""
import html
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"

# id, 大 emoji, 标签, 标题, 副标题, 底部一行, 渐变色
POSTERS = [
    ("xmas2026", "🎄🐱🦌", "圣诞限定", "圣诞限定宠物上线", "驯鹿咪限时登场 · 集雪花兑换", "12-20 ~ 12-31", "#c62f3b", "#2f7d4f"),
    ("contest2026", "🏆🐱🕶️", "人气活动", "萌宠选美大赛", "前三名送限定装扮「酷酷墨镜」", "11-25 ~ 12-05 · 每天拉票 3 次", "#7b4dd6", "#ff7fa8"),
    ("comeback7", "🐟🐱💤", "回归礼包", "你的猫咪饿了", "回来领 200 金币 + 10 份猫粮", "7 天没上线的铲屎官专属", "#ff8a4c", "#ffc15e"),
    ("first_charge", "🎁💎✨", "新手专享", "首充礼包", "首次充值送双倍钻石 + 限定头像框", "新玩家 7 天内有效", "#ff6b9a", "#ffb36b"),
    ("vip_sale", "👑🛍️💎", "VIP 专属", "VIP 本周全场 7 折", "圣诞装扮通行证仅需 ¥48", "仅限本周", "#3a2f6b", "#c9a227"),
    ("v1_2_0", "🆕🐱🦌", "版本更新", "新版本 1.2.0 上线", "新宠物驯鹿咪 · 好友互访喂食", "更新后登录领 💎 x50", "#2f80ed", "#56ccf2"),
    ("maint_1128", "🛠️🐱💤", "停服公告", "11 月 28 日停服维护", "02:00 - 06:00 暂停登录", "维护结束全服发放 🪙 300 补偿", "#4a5568", "#8e7468"),
]

FONT = "'Microsoft YaHei UI','Microsoft YaHei','Segoe UI Emoji',sans-serif"


def poster_html(emoji, tag, title, sub, foot, c1, c2):
    e = html.escape
    return f"""<!doctype html><meta charset="utf-8"><style>
html,body{{margin:0;width:1000px;height:500px;overflow:hidden}}
body{{background:linear-gradient(135deg,{c1},{c2});font-family:{FONT};color:#fff;position:relative}}
.paws{{position:absolute;inset:0;opacity:.12;font-size:60px;line-height:110px;letter-spacing:60px;padding:10px 30px;word-break:break-all}}
.tag{{position:absolute;left:60px;top:56px;background:rgba(255,255,255,.22);border:2px solid rgba(255,255,255,.6);
 border-radius:30px;padding:8px 22px;font-size:26px;font-weight:700}}
.title{{position:absolute;left:60px;top:140px;font-size:72px;font-weight:900;text-shadow:0 6px 18px rgba(0,0,0,.25);width:600px;line-height:1.1}}
.sub{{position:absolute;left:62px;top:{'318' if len(title) > 8 else '250'}px;font-size:32px;font-weight:700;width:560px}}
.foot{{position:absolute;left:62px;bottom:48px;font-size:24px;opacity:.9}}
.emoji{{position:absolute;right:50px;top:50%;transform:translateY(-50%);font-size:120px;line-height:1.15;text-align:center;width:300px;
 filter:drop-shadow(0 10px 20px rgba(0,0,0,.25))}}
.brand{{position:absolute;right:40px;bottom:30px;font-size:22px;opacity:.85}}
</style><body><div class="paws">{'🐾' * 40}</div>
<div class="tag">{e(tag)}</div><div class="title">{e(title)}</div><div class="sub">{e(sub)}</div>
<div class="foot">{e(foot)}</div><div class="emoji">{e(emoji[:2])}<br>{e(emoji[2:])}</div>
<div class="brand">🐾 喵喵小屋</div></body>"""


AVATAR = f"""<!doctype html><meta charset="utf-8"><style>
html,body{{margin:0;width:256px;height:256px;overflow:hidden;background:transparent}}
div{{width:256px;height:256px;border-radius:50%;background:radial-gradient(circle at 35% 30%,#fff4e4,#ffdde9);
 display:flex;align-items:center;justify-content:center;font-size:170px;font-family:{FONT}}}
</style><body><div>🐱</div></body>"""

# 小图标：Android 状态栏只取形状（白色 + 透明），彩色 emoji 会变成白块，所以画一个白色猫爪。
SMALL = """<!doctype html><meta charset="utf-8"><style>
html,body{margin:0;width:96px;height:96px;overflow:hidden;background:transparent}</style><body>
<svg width="96" height="96" viewBox="0 0 96 96" fill="#fff">
<ellipse cx="48" cy="62" rx="22" ry="18"/><ellipse cx="22" cy="40" rx="9" ry="12"/><ellipse cx="38" cy="24" rx="9" ry="12"/>
<ellipse cx="58" cy="24" rx="9" ry="12"/><ellipse cx="74" cy="40" rx="9" ry="12"/></svg></body>"""


def shoot(html_text, out: Path, w, h, transparent=False):
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as d:
        src = Path(d) / "p.html"
        src.write_text(html_text, encoding="utf-8")
        args = [EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                f"--window-size={w},{h}", f"--screenshot={out}", "--force-device-scale-factor=1"]
        if transparent:
            args.append("--default-background-color=00000000")
        subprocess.run(args + [src.as_uri()], capture_output=True, timeout=60)
    print(f"{out.relative_to(ROOT)}  {out.stat().st_size // 1024} KB")


def main():
    for pid, emoji, tag, title, sub, foot, c1, c2 in POSTERS:
        shoot(poster_html(emoji, tag, title, sub, foot, c1, c2),
              ROOT / "assets" / "posters" / f"{pid}.png", 1000, 500)
    shoot(AVATAR, ROOT / "assets" / "icons" / "large_icon.png", 256, 256, transparent=True)
    shoot(SMALL, ROOT / "assets" / "icons" / "small_icon.png", 96, 96, transparent=True)


if __name__ == "__main__":
    main()
