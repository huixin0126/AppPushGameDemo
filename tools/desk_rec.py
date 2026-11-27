"""电脑整屏录制（ffmpeg gdigrab），配合 scrcpy 手机投屏做“左控制台 / 右手机”同屏视频。

    python tools/desk_rec.py start <输出目录>   开始录（后台）
    python tools/desk_rec.py stop               停止，并把 .mkv 转成 .mp4

先录成 mkv（进程被结束也不会损坏），停止后无损转成 mp4。
"""
import json
import os
import subprocess
import sys
import time
from pathlib import Path

FFMPEG = (Path(os.environ["LOCALAPPDATA"]) / "Microsoft/WinGet/Packages"
          / "Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe/ffmpeg-9.1-full_build/bin/ffmpeg.exe")
STATE = Path(os.environ["TEMP"]) / "desk_rec_state.json"


def start(out_dir):
    out = Path(out_dir).resolve()
    out.mkdir(parents=True, exist_ok=True)
    mkv = out / "desktop.mkv"
    log = open(out / "desktop_ffmpeg.log", "w")
    p = subprocess.Popen(
        [str(FFMPEG), "-y", "-f", "gdigrab", "-framerate", "10", "-draw_mouse", "1",
         "-i", "desktop", "-c:v", "libx264", "-preset", "ultrafast", "-tune", "zerolatency", "-crf", "28", "-g", "20",
         "-pix_fmt", "yuv420p", "-flush_packets", "1", str(mkv)],
        stdin=subprocess.DEVNULL, stdout=log, stderr=log,
        creationflags=subprocess.CREATE_NEW_PROCESS_GROUP | subprocess.CREATE_NO_WINDOW)
    t0 = time.time()
    STATE.write_text(json.dumps({"pid": p.pid, "mkv": str(mkv), "t": t0}))
    (out / "desktop_t0.txt").write_text(str(t0))
    time.sleep(2)
    print(f"{time.strftime('%H:%M:%S')} 电脑录屏开始 → {mkv}" if p.poll() is None
          else "录屏启动失败，看 desktop_ffmpeg.log")


def stop():
    st = json.loads(STATE.read_text())
    subprocess.run(["taskkill", "/PID", str(st["pid"]), "/F"], capture_output=True)
    time.sleep(1.5)
    mkv = Path(st["mkv"])
    mp4 = mkv.with_suffix(".mp4")
    subprocess.run([str(FFMPEG), "-y", "-i", str(mkv), "-c", "copy",
                    "-movflags", "+faststart", str(mp4)], capture_output=True)
    if mp4.exists() and mp4.stat().st_size > 0:
        mkv.unlink(missing_ok=True)
        print(f"{time.strftime('%H:%M:%S')} 电脑录屏结束 {time.time() - st['t']:.0f}s → {mp4}"
              f"（{mp4.stat().st_size // 1024 // 1024} MB）")
    else:
        print(f"转 mp4 失败，原始文件保留：{mkv}")
    STATE.unlink(missing_ok=True)


if __name__ == "__main__":
    if len(sys.argv) >= 2 and sys.argv[1] == "stop":
        stop()
    elif len(sys.argv) >= 3 and sys.argv[1] == "start":
        start(sys.argv[2])
    else:
        sys.exit(__doc__)
