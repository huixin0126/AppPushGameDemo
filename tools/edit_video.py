"""给 side_by_side.mp4 剪辑 + 加字幕。

    python tools/edit_video.py tools/video_edits.json [名称 ...]

video_edits.json：[{"name", "dir", "segs": [[开始, 结束, 速度], ...], "caps": [[开始, 结束, "字幕"], ...]}]
- 时间都按原视频计算（秒）；速度 1 = 原速，>1 = 快进，0 = 剪掉
- 字幕用 \\N 换行；快进段自动在右上角显示“快进 ×N”
输出：recordings/字幕版/<name>.mp4
"""
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import find_toasts  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = Path(os.environ["OUT_DIR"]).resolve() if os.environ.get("OUT_DIR") else ROOT / "recordings" / "字幕版"
FAST = bool(os.environ.get("FAST"))  # 加快节奏：原速段 ×1.3，快进段再加速


def pace(sp):
    if not FAST or sp <= 0:
        return sp
    if sp == 1:
        return 1.3
    if sp < 3:
        return round(sp * 1.6, 1)
    return min(round(sp * 2.5), 40)
FFMPEG = str(Path(os.environ["LOCALAPPDATA"]) / "Microsoft/WinGet/Packages/Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe/ffmpeg-9.1-full_build/bin/ffmpeg.exe")

ASS_HEAD = """[Script Info]
ScriptType: v4.00+
PlayResX: 1920
PlayResY: 1080
WrapStyle: 0

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Cap,Microsoft YaHei,46,&H00FFFFFF,&H00FFFFFF,&HC0000000,&H00000000,1,0,0,0,100,100,0,0,3,14,0,2,60,620,46,1
Style: FF,Microsoft YaHei,40,&H0000E5FF,&H0000E5FF,&HC0000000,&H00000000,1,0,0,0,100,100,0,0,3,10,0,9,40,630,90,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
"""


def ts(t):
    t = max(0.0, t)
    h, m = int(t // 3600), int(t % 3600 // 60)
    return f"{h}:{m:02d}:{t % 60:05.2f}"


USER_BOX = (5, 785, 200, 62)  # 电脑画面左下角的登录用户信息（头像 + 名字 + 组织），全程模糊


def build(e):
    # segs: [开始, 结束, 速度, (可选)借用的其它场景目录]；caps: [开始, 结束, 字幕, (可选)同一个目录]
    allsegs = [(s[0], s[1], pace(s[2]), s[3] if len(s) > 3 else e["dir"]) for s in e["segs"]]
    segs = [s for s in allsegs if s[2] > 0]
    dirs = list(dict.fromkeys(s[3] for s in segs))

    # 原时间（某个目录） → 输出时间
    def mapt(t, d=None):
        d = d or e["dir"]
        out = 0.0
        for a, b, sp, sd in allsegs:
            if sd == d:
                if t < a:
                    return out
                if t <= b:
                    return out + ((t - a) / sp if sp > 0 else 0)
            if sp > 0:
                out += (b - a) / sp
        return out

    lines = [ASS_HEAD]
    for c in e["caps"]:
        a, b, text = c[:3]
        d = c[3] if len(c) > 3 else None
        oa, ob = mapt(a, d), mapt(b, d)
        if ob - oa > 0.2:
            lines.append(f"Dialogue: 0,{ts(oa)},{ts(ob)},Cap,,0,0,0,,{text}\n")
    for a, b, sp, d in segs:
        if sp >= 2:
            lines.append(f"Dialogue: 1,{ts(mapt(a, d))},{ts(mapt(b, d))},FF,,0,0,0,,快进 ×{sp:g}\n")
    tmp = Path(tempfile.mkdtemp())
    (tmp / "c.ass").write_text("".join(lines), encoding="utf-8")

    pre, args = "", []
    ux, uy, uw, uh = USER_BOX
    x, y, w, h = find_toasts.BOX
    for k, d in enumerate(dirs):
        args += ["-i", str(ROOT / d / "side_by_side.mp4")]
        # 左下角用户信息：全程模糊
        retitle = ""
        if (d != e["dir"] or e.get("force_title")) and e.get("title"):  # 借来的片段 / 复用旧录像：左上角标题换成本场景的
            t = e["title"].replace(":", "\\:").replace("'", "")
            retitle = (",drawbox=x=0:y=0:w=1350:h=80:color=0x000000:t=fill,"
                       f"drawtext=fontfile='C\\:/Windows/Fonts/msyh.ttc':text='{t}':x=20:y=20:fontsize=30:"
                       "fontcolor=white:box=1:boxcolor=0x000000AA:boxborderw=10")
        pre += (f"[{k}:v]split[b{k}][u{k}];[u{k}]crop={uw}:{uh}:{ux}:{uy},boxblur=12:3[ub{k}];"
                f"[b{k}][ub{k}]overlay={ux}:{uy}{retitle}[m{k}];")
        # 右下角 Windows 通知弹窗：出现时模糊
        spans = find_toasts.find(ROOT / d)
        if spans:
            en = "+".join(f"between(t,{a},{b})" for a, b in spans)
            pre += (f"[m{k}]split[c{k}][t{k}];[t{k}]crop={w}:{h}:{x}:{y},boxblur=18:3[tb{k}];"
                    f"[c{k}][tb{k}]overlay={x}:{y}:enable='{en}'[src{k}];")
        else:
            pre += f"[m{k}]null[src{k}];"
        # 条目自定义的模糊框（例如录屏时挡在画面上的其他窗口）：[x, y, w, h, [[开始, 结束], ...]]，时间是原片秒数
        cur = f"src{k}"
        if d == e["dir"]:
            for j, (bx, by, bw, bh, bspans) in enumerate(e.get("blurs", [])):
                en = "+".join(f"between(t,{a},{b})" for a, b in bspans)
                pre += (f"[{cur}]split[bp{k}_{j}][bq{k}_{j}];[bq{k}_{j}]crop={bw}:{bh}:{bx}:{by},boxblur=20:4[bb{k}_{j}];"
                        f"[bp{k}_{j}][bb{k}_{j}]overlay={bx}:{by}:enable='{en}'[bo{k}_{j}];")
                cur = f"bo{k}_{j}"
        n = sum(1 for s in segs if s[3] == d)
        pre += f"[{cur}]split={n}" + "".join(f"[s{k}_{i}]" for i in range(n)) + ";"
    parts, used = [], {d: 0 for d in dirs}
    for i, (a, b, sp, d) in enumerate(segs):
        k = dirs.index(d)
        parts.append(f"[s{k}_{used[d]}]trim={a}:{b},setpts=(PTS-STARTPTS)/{sp}[v{i}]")
        used[d] += 1
    fc = pre + ";".join(parts) + ";" + "".join(f"[v{i}]" for i in range(len(segs))) + \
        f"concat=n={len(segs)}:v=1:a=0,fps=15[cat];[cat]subtitles=c.ass:fontsdir=C\\\\:/Windows/Fonts[v]"
    OUT.mkdir(parents=True, exist_ok=True)
    out = OUT / f"{e['name']}.mp4"
    r = subprocess.run([FFMPEG, "-y", "-loglevel", "error", *args, "-filter_complex", fc, "-map", "[v]",
                        "-c:v", "libx264", "-preset", "veryfast", "-crf", "23", "-pix_fmt", "yuv420p",
                        "-movflags", "+faststart", str(out)],
                       cwd=tmp, capture_output=True, text=True, encoding="utf-8", errors="replace")
    print(e["name"], "失败：", r.stderr[-1200:]) if r.returncode else print(f"{out.name} 完成")


if __name__ == "__main__":
    edits = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    want = set(sys.argv[2:])
    for e in edits:
        if not want or e["name"] in want:
            build(e)
