"""把一张截图放进场景的 left/（文件名 = 截图文件修改时间）：
python tools/addleft.py <场景目录> <截图> <说明> [裁剪宽度比例，默认 1]"""
import os, subprocess, sys
from pathlib import Path
d, src, label = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
frac = float(sys.argv[4]) if len(sys.argv) > 4 else 1.0
(d / "left").mkdir(parents=True, exist_ok=True)
dst = d / "left" / f"{os.path.getmtime(src):.2f}_{label}.png"
ff = Path(os.environ["LOCALAPPDATA"]) / "Microsoft/WinGet/Packages/Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe/ffmpeg-9.1-full_build/bin/ffmpeg.exe"
subprocess.run([str(ff), "-y", "-loglevel", "error", "-i", str(src), "-vf", f"crop=trunc(iw*{frac}/2)*2:ih:0:0", str(dst)])
print(dst.name)
