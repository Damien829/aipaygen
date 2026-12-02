"""SMASH trailer (30 s, 1920x1080) for the store page, from real Studio recordings.

  py marketing/make_trailer.py <fights.mp4> <arenas.mp4> <club.mp4>
Writes marketing/trailer.mp4. Needs imageio-ffmpeg (pip install imageio-ffmpeg).
Cut: title card -> fights (combos, kicks, hit effects) -> sped-up arena flyover -> Social Club -> end card.
Very little text, the gold SMASH logo only.
"""
import os
import subprocess
import sys

import imageio_ffmpeg
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_thumbs import outlined_text, starburst, speed_lines, logo  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
FF = imageio_ffmpeg.get_ffmpeg_exe()
W, H = 1920, 1080


def card(path, hook, sub=None):
    img = Image.new("RGBA", (W, H), (70, 170, 255, 255))
    d = ImageDraw.Draw(img)
    for y in range(H):  # sky gradient
        t = y / H
        d.line([(0, y), (W, y)], fill=(int(60 + 90 * t), int(160 + 70 * t), 255, 255))
    fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    speed_lines(fx, W / 2, H / 2, 3, inner=260)
    starburst(fx, W / 2, H / 2, 330, 4)
    img.alpha_composite(fx)
    lg = logo(1100)
    img.alpha_composite(lg, ((W - lg.width) // 2, (H - lg.height) // 2 - (60 if sub else 0)))
    if sub:
        t = outlined_text(sub, 90, (255, 255, 255), (220, 235, 255), outline=12)
        img.alpha_composite(t, ((W - t.width) // 2, H // 2 + 150))
    img.convert("RGB").save(path)


def caption(path, text):
    t = outlined_text(text, 110, (255, 236, 90), (255, 120, 30), outline=14)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    img.alpha_composite(t, ((W - t.width) // 2, H - t.height - 40))
    img.save(path)


def main(fights, arenas, club):
    tmp = os.path.join(HERE, "_trailer_tmp")
    os.makedirs(tmp, exist_ok=True)
    card(os.path.join(tmp, "title.png"), "SMASH")
    card(os.path.join(tmp, "end.png"), "SMASH", "PLAY NOW!")
    caption(os.path.join(tmp, "cap_arenas.png"), "6 ARENAS")
    caption(os.path.join(tmp, "cap_club.png"), "HANG OUT!")
    fit = "crop=ih*16/9:ih,scale=1920:1080,setsar=1,fps=30,format=yuv420p"
    graph = ";".join([
        f"[0:v]{fit},trim=0.5:11.5,setpts=PTS-STARTPTS[f]",
        "[0:a]atrim=0.5:11.5,asetpts=PTS-STARTPTS[fa]",
        f"[1:v]{fit},trim=0.3:15.3,setpts=(PTS-STARTPTS)/1.875[a0]",
        "[a0][5:v]overlay=0:0[a]",
        f"[2:v]{fit},trim=0.2:3.4,setpts=PTS-STARTPTS[c1]",
        f"[2:v]{fit},trim=5.8:8.6,setpts=PTS-STARTPTS[c2]",
        "[c1][c2]concat=n=2:v=1:a=0[c0]",
        "[c0][6:v]overlay=0:0[c]",
        "[3:v]format=yuv420p,fps=30,setsar=1[t]",
        "[4:v]format=yuv420p,fps=30,setsar=1[e]",
        "[t][f][a][c][e]concat=n=5:v=1:a=0[v]",
        "anullsrc=r=48000:cl=stereo,atrim=0:2.5[s1]",
        "anullsrc=r=48000:cl=stereo,atrim=0:8[s2]",
        "[2:a]atrim=0.2:3.4,asetpts=PTS-STARTPTS[ca1]",
        "[2:a]atrim=5.8:8.6,asetpts=PTS-STARTPTS[ca2]",
        "anullsrc=r=48000:cl=stereo,atrim=0:2.5[s3]",
        "[s1][fa][s2][ca1][ca2][s3]concat=n=6:v=0:a=1[au]",
    ])
    out = os.path.join(HERE, "trailer.mp4")
    cmd = [FF, "-y", "-i", fights, "-i", arenas, "-i", club,
           "-loop", "1", "-t", "2.5", "-i", os.path.join(tmp, "title.png"),
           "-loop", "1", "-t", "2.5", "-i", os.path.join(tmp, "end.png"),
           "-i", os.path.join(tmp, "cap_arenas.png"), "-i", os.path.join(tmp, "cap_club.png"),
           "-filter_complex", graph, "-map", "[v]", "-map", "[au]",
           "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k",
           "-movflags", "+faststart", "-t", "30", out]
    subprocess.run(cmd, check=True)
    print("made", out)


if __name__ == "__main__":
    main(*sys.argv[1:4])
