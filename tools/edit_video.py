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
OUT = ROOT / "recordings" / "字幕版"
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


def build(e):
    src = ROOT / e["dir"] / "side_by_side.mp4"
    segs = [s for s in e["segs"] if s[2] > 0]
    # 原时间 → 输出时间
    def mapt(t):
        out = 0.0
        for a, b, sp in e["segs"]:
            if sp <= 0:
                if t >= b:
                    continue
                if t >= a:
                    return out
                return out
            if t <= a:
                return out
            out += (min(t, b) - a) / sp
            if t <= b:
                return out
        return out

    lines = [ASS_HEAD]
    for a, b, text in e["caps"]:
        oa, ob = mapt(a), mapt(b)
        if ob - oa > 0.2:
            lines.append(f"Dialogue: 0,{ts(oa)},{ts(ob)},Cap,,0,0,0,,{text}\n")
    for a, b, sp in segs:
        if sp > 1:
            lines.append(f"Dialogue: 1,{ts(mapt(a))},{ts(mapt(b))},FF,,0,0,0,,快进 ×{sp:g}\n")
    tmp = Path(tempfile.mkdtemp())
    ass = tmp / "c.ass"
    ass.write_text("".join(lines), encoding="utf-8")

    # 电脑右下角的 Windows 通知弹窗 → 模糊
    spans = find_toasts.find(ROOT / e["dir"])
    x, y, w, h = find_toasts.BOX
    pre = ""
    if spans:
        en = "+".join(f"between(t,{a},{b})" for a, b in spans)
        pre = (f"[0:v]split[base][cp];[cp]crop={w}:{h}:{x}:{y},boxblur=18:3[bl];"
               f"[base][bl]overlay={x}:{y}:enable='{en}'[src];")
    else:
        pre = "[0:v]null[src];"
    pre += f"[src]split={len(segs)}" + "".join(f"[s{i}]" for i in range(len(segs))) + ";"
    parts = []
    for i, (a, b, sp) in enumerate(segs):
        parts.append(f"[s{i}]trim={a}:{b},setpts=(PTS-STARTPTS)/{sp}[v{i}]")
    fc = pre + ";".join(parts) + ";" + "".join(f"[v{i}]" for i in range(len(segs))) + \
        f"concat=n={len(segs)}:v=1:a=0,fps=15[cat];[cat]subtitles=c.ass:fontsdir=C\\\\:/Windows/Fonts[v]"
    OUT.mkdir(parents=True, exist_ok=True)
    out = OUT / f"{e['name']}.mp4"
    r = subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-i", str(src), "-filter_complex", fc, "-map", "[v]",
                        "-c:v", "libx264", "-preset", "veryfast", "-crf", "23", "-pix_fmt", "yuv420p",
                        "-movflags", "+faststart", str(out)],
                       cwd=tmp, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if r.returncode:
        print(e["name"], "失败：", r.stderr[-1200:])
    else:
        print(f"{out.name}  {mapt(e['segs'][-1][1]):.0f}s")


if __name__ == "__main__":
    edits = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    want = set(sys.argv[2:])
    for e in edits:
        if not want or e["name"] in want:
            build(e)
