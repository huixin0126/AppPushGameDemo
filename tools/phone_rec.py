"""手机录屏（scrcpy 无窗口录制，不限时长，不影响 PhoneMirror 投屏窗口）。

    python tools/phone_rec.py start <输出目录>   → <输出目录>/phone.mkv，记录开始时间
    python tools/phone_rec.py stop
"""
import json
import os
import subprocess
import sys
import time
from pathlib import Path

SCRCPY = (Path(os.environ["LOCALAPPDATA"]) / "Microsoft/WinGet/Packages"
          / "Genymobile.scrcpy_Microsoft.Winget.Source_8wekyb3d8bbwe/scrcpy-win64-v5.0.1/scrcpy.exe")
ADB = str(Path(os.environ["LOCALAPPDATA"]) / "Android/Sdk/platform-tools/adb.exe")
STATE = Path(os.environ["TEMP"]) / "phone_rec_state.json"


def start(out_dir):
    out = Path(out_dir).resolve()
    out.mkdir(parents=True, exist_ok=True)
    mkv = out / "phone.mkv"
    env = dict(os.environ, ADB=ADB)
    log = open(out / "phone_rec.log", "w")
    p = subprocess.Popen([str(SCRCPY), "--no-playback", "--no-window", "--no-audio", "--no-control",
                          "--max-size=1280", f"--record={mkv}", "--record-format=mkv"],
                         stdin=subprocess.DEVNULL, stdout=log, stderr=log, env=env,
                         creationflags=subprocess.CREATE_NEW_PROCESS_GROUP | subprocess.CREATE_NO_WINDOW)
    time.sleep(3)
    t0 = time.time()
    STATE.write_text(json.dumps({"pid": p.pid, "mkv": str(mkv), "t0": t0}))
    (out / "phone_t0.txt").write_text(str(t0))
    print(f"{time.strftime('%H:%M:%S')} 手机录屏开始" if p.poll() is None else "手机录屏启动失败")


def stop():
    st = json.loads(STATE.read_text())
    subprocess.run(["taskkill", "/PID", str(st["pid"]), "/F"], capture_output=True)
    time.sleep(1.5)
    STATE.unlink(missing_ok=True)
    print(f"{time.strftime('%H:%M:%S')} 手机录屏结束 {time.time() - st['t0']:.0f}s → {st['mkv']}")


if __name__ == "__main__":
    if sys.argv[1:2] == ["stop"]:
        stop()
    elif sys.argv[1:2] == ["start"] and len(sys.argv) > 2:
        start(sys.argv[2])
    else:
        sys.exit(__doc__)
