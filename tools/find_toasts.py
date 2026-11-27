"""找出 side_by_side.mp4 左下角电脑屏幕右下角弹出的 Windows 通知（深色小框）出现的时间段。

    python tools/find_toasts.py recordings/<场景>   → 打印 [[开始, 结束], ...]
"""
import os
import subprocess
import sys
from pathlib import Path

FF = str(Path(os.environ["LOCALAPPDATA"]) / "Microsoft/WinGet/Packages/Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe/ffmpeg-9.1-full_build/bin/ffmpeg.exe")
BOX = (1010, 790, 340, 85)  # x, y, w, h（side_by_side 1920x1080 坐标）
FPS = 2


def find(d):
    x, y, w, h = BOX
    raw = subprocess.run([FF, "-loglevel", "error", "-i", str(Path(d) / "side_by_side.mp4"),
                          "-vf", f"fps={FPS},crop={w}:{h}:{x}:{y},scale=34:8,format=gray", "-f", "rawvideo", "-"],
                         capture_output=True).stdout
    n = 34 * 8
    dark = []
    for i in range(len(raw) // n):
        px = raw[i * n:(i + 1) * n]
        dark.append(sum(1 for p in px if p < 70) > n * 0.35)
    spans, start = [], None
    for i, v in enumerate(dark + [False]):
        if v and start is None:
            start = i
        if not v and start is not None:
            spans.append([max(0, start / FPS - 1), i / FPS + 1])
            start = None
    return spans


if __name__ == "__main__":
    print(find(sys.argv[1]))
