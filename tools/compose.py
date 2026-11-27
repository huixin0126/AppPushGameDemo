"""把“控制台 / Postman 截图（左）+ 手机录屏（右）”拼成同屏视频。

    python tools/compose.py <场景目录> [标题]

场景目录里要有：
    phone.mkv + phone_t0.txt          （phone_rec.py 录的，t0 = 开始录制的时间戳）
    left/<时间戳>_<说明>.png           （左侧截图，文件名开头是 Unix 时间戳，到下一张之前一直显示）
输出：<场景目录>/side_by_side.mp4（1920x1080，左 1350 宽，右手机）
"""
import os
import subprocess
import sys
import tempfile
from pathlib import Path

FF = (Path(os.environ["LOCALAPPDATA"]) / "Microsoft/WinGet/Packages"
      / "Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe/ffmpeg-9.1-full_build/bin")
FFMPEG, FFPROBE = str(FF / "ffmpeg.exe"), str(FF / "ffprobe.exe")
FONT = "C\\:/Windows/Fonts/msyh.ttc"


def duration(p):
    out = subprocess.run([FFPROBE, "-v", "error", "-show_entries", "format=duration",
                          "-of", "csv=p=0", str(p)], capture_output=True, text=True).stdout
    return float(out.strip() or 0)


def main(d, title=""):
    d = Path(d).resolve()
    phone = d / "phone.mp4"
    if not phone.exists() or phone.stat().st_mtime < (d / "phone.mkv").stat().st_mtime:
        # 录屏是强制结束的，mkv 头里没有时长：先无损转成 mp4
        subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-i", str(d / "phone.mkv"),
                        "-c", "copy", str(phone)])
    t0 = float((d / "phone_t0.txt").read_text())
    total = duration(phone)
    imgs = sorted((d / "left").glob("*.png"), key=lambda p: float(p.name.split("_")[0]))
    if not imgs:
        sys.exit("left/ 里没有截图")
    # concat 列表：每张图显示到下一张图的时间点
    lines = []
    for i, p in enumerate(imgs):
        start = max(0.0, float(p.name.split("_")[0]) - t0) if i else 0.0
        end = (float(imgs[i + 1].name.split("_")[0]) - t0) if i + 1 < len(imgs) else total
        lines += [f"file '{p.as_posix()}'", f"duration {max(0.1, end - start):.2f}"]
    lines.append(f"file '{imgs[-1].as_posix()}'")
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as f:
        f.write("\n".join(lines))
        lst = f.name
    label = title.replace(":", "\\:").replace("'", "")
    vf = (
        "[0:v]scale=1350:1080:force_original_aspect_ratio=decrease,"
        "pad=1350:1080:(ow-iw)/2:(oh-ih)/2:color=0x1e1e1e,setsar=1,fps=15[l];"
        "[1:v]scale=-2:1040,pad=570:1080:(ow-iw)/2:(oh-ih)/2:color=0x1e1e1e,setsar=1,fps=15[r];"
        "[l][r]hstack=inputs=2[s];"
        f"[s]drawtext=fontfile='{FONT}':text='{label}':x=20:y=20:fontsize=30:fontcolor=white:"
        "box=1:boxcolor=0x000000AA:boxborderw=10,"
        f"drawtext=fontfile='{FONT}':text='%{{pts\\:gmtime\\:{int(t0) + 8 * 3600}\\:%H\\\\\\:%M\\\\\\:%S}}':"
        "x=w-200:y=20:fontsize=30:fontcolor=white:box=1:boxcolor=0x000000AA:boxborderw=10[v]"
    )
    out = d / "side_by_side.mp4"
    r = subprocess.run([FFMPEG, "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst,
                        "-i", str(phone), "-filter_complex", vf, "-map", "[v]", "-t", f"{total:.2f}",
                        "-c:v", "libx264", "-preset", "veryfast", "-crf", "26", "-pix_fmt", "yuv420p",
                        str(out)], capture_output=True, text=True)
    os.unlink(lst)
    if r.returncode:
        sys.exit(r.stderr[-1500:])
    print(f"已生成 {out}（{total:.0f}s）")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "")
