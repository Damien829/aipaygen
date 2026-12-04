"""SMASH store art from real gameplay (store/shots2/*.png, recorded in Studio on 2026-12-04).

Run:  py store/make_store_art.py [out_dir]
Makes icon_512.png and thumb_1..3.png (1920x1080) with the bold SMASH logo, into out_dir
(default: the "SMASH store art" folder on the Desktop). Reuses the helpers in make_thumbs.py.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from make_thumbs import W, H, cover, gradient_text, punch_up, speed_lines, vignette  # noqa: E402

SHOTS = os.path.join(HERE, "shots2")

# shot, focus x (0..1), headline, colors (top, bottom), headline at "top" or "bottom"
THUMBS = [
    ("impact.png", 0.55, "KNOCK THEM OFF\nTHE STAGE!", ((255, 235, 80), (255, 120, 30)), "top"),
    ("launch.png", 0.50, "THE MORE DAMAGE,\nTHE FARTHER THEY FLY!", ((120, 255, 255), (70, 150, 255)), "bottom"),
    ("raygun.png", 0.62, "GRAB A WEAPON.\nWIN THE BRAWL!", ((255, 235, 80), (255, 120, 30)), "top"),
]


def load_logo(width):
    logo = Image.open(os.path.join(HERE, "logo_fire.png")).convert("RGBA")
    logo = logo.crop(logo.getbbox())
    return logo.resize((width, int(logo.height * width / logo.width)), Image.LANCZOS)


def sharpen(img):
    # The shots are video frames scaled up ~1.7x: a light unsharp mask brings the edges back.
    return img.filter(ImageFilter.UnsharpMask(radius=2.2, percent=90, threshold=2))


def thumb(i, shot, fx, headline, colors, where, out):
    img = Image.open(os.path.join(SHOTS, shot)).convert("RGB")
    img = vignette(punch_up(sharpen(cover(img, fx)))).convert("RGBA")
    speed_lines(img, i)
    logo = load_logo(560)
    # Logo top-left, unless a fighter is flying through that corner (then top-right).
    img.alpha_composite(logo, (36, 28) if where == "top" else (W - logo.width - 36, 28))
    text = gradient_text(headline, 104, colors[0], colors[1])
    max_w = W - logo.width - 90
    if text.width > max_w:
        text = text.resize((max_w, int(text.height * max_w / text.width)), Image.LANCZOS)
    y = 24 if where == "top" else H - text.height - 20
    img.alpha_composite(text, (W - text.width - 30, y))
    path = os.path.join(out, f"thumb_{i}.png")
    img.convert("RGB").save(path)
    print("made", path)


def icon(out):
    # A tight square on the hit: the fighter, the white-hot impact and its streaks, logo across the bottom.
    shot = Image.open(os.path.join(SHOTS, "impact.png")).convert("RGB")
    side = shot.height
    cx = int(shot.width * 0.60)
    left = max(0, min(shot.width - side, cx - side // 2))
    sq = shot.crop((left, 0, left + side, side)).resize((1024, 1024), Image.LANCZOS)
    sq = sharpen(sq)
    sq = ImageEnhance.Color(sq).enhance(1.4)
    sq = ImageEnhance.Contrast(sq).enhance(1.15).convert("RGBA")
    # dark fade at the bottom so the logo reads at small sizes
    fade = Image.new("L", (1024, 1024), 0)
    d = ImageDraw.Draw(fade)
    for y in range(560, 1024):
        d.line([(0, y), (1024, y)], fill=int(220 * (y - 560) / 464))
    dark = Image.new("RGBA", (1024, 1024), (15, 8, 35, 255))
    sq = Image.composite(dark, sq, fade)
    logo = load_logo(940)
    sq.alpha_composite(logo, ((1024 - logo.width) // 2, 1024 - logo.height - 30))
    path = os.path.join(out, "icon_512.png")
    sq.resize((512, 512), Image.LANCZOS).convert("RGB").save(path)
    print("made", path)


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.expanduser("~"), "OneDrive", "Desktop", "SMASH store art")
    os.makedirs(out, exist_ok=True)
    icon(out)
    for n, t in enumerate(THUMBS, 1):
        thumb(n, *t, out)
