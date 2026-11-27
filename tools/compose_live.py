"""同屏视频（实时录屏版）：左 = 电脑录屏里的浏览器窗格（裁剪），右 = 手机录屏，按开始时间对齐。

    python tools/compose_live.py <场景目录> <标题> [裁剪 x,y,w,h，默认 360,120,1560,960]
需要：desktop.mp4 + desktop_t0.txt（desk_rec.py），phone.mkv + phone_t0.txt（phone_rec.py）
输出：<场景目录>/side_by_side.mp4
"""
import os
import subprocess
import sys
from pathlib import Path

FF = (Path(os.environ["LOCALAPPDATA"]) / "Microsoft/WinGet/Packages"
      / "Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe/ffmpeg-9.1-full_build/bin")
FFMPEG = str(FF / "ffmpeg.exe")
FONT = "C\:/Windows/Fonts/msyh.ttc"

d = Path(sys.argv[1]).resolve()
title = sys.argv[2].replace(":", "\:").replace("'", "")
x, y, w, h = (sys.argv[3] if len(sys.argv) > 3 else "360,120,1560,960").split(",")
dt0 = float((d / "desktop_t0.txt").read_text())
pt0 = float((d / "phone_t0.txt").read_text())
phone = d / "phone.mp4"
subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-i", str(d / "phone.mkv"), "-c", "copy", str(phone)])
start = max(dt0, pt0)
vf = (f"[0:v]crop={w}:{h}:{x}:{y},scale=1350:-2,pad=1350:1080:0:(oh-ih)/2:color=0x1e1e1e,setsar=1,fps=15[l];"
      "[1:v]scale=-2:1040,pad=570:1080:(ow-iw)/2:(oh-ih)/2:color=0x1e1e1e,setsar=1,fps=15[r];"
      "[l][r]hstack=inputs=2[s];"
      f"[s]drawtext=fontfile='{FONT}':text='{title}':x=20:y=20:fontsize=30:fontcolor=white:box=1:boxcolor=0x000000AA:boxborderw=10,"
      f"drawtext=fontfile='{FONT}':text='%{{pts\\:gmtime\\:{int(start) + 8 * 3600}\\:%H\\\\\\:%M\\\\\\:%S}}':"
      "x=w-200:y=20:fontsize=30:fontcolor=white:box=1:boxcolor=0x000000AA:boxborderw=10[v]")
r = subprocess.run([FFMPEG, "-y", "-loglevel", "error",
                    "-ss", f"{start - dt0:.2f}", "-i", str(d / "desktop.mp4"),
                    "-ss", f"{start - pt0:.2f}", "-i", str(phone),
                    "-filter_complex", vf, "-map", "[v]", "-shortest",
                    "-c:v", "libx264", "-preset", "veryfast", "-crf", "24", "-pix_fmt", "yuv420p",
                    str(d / "side_by_side.mp4")], capture_output=True, text=True, encoding="utf-8", errors="replace")
if r.returncode:
    sys.exit(r.stderr[-1500:])
print("已生成", d / "side_by_side.mp4")
