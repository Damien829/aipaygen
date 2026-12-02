"""Builds the 1920x1080 store thumbnails from real gameplay shots (store/shots/*.jpg).

Run after make_logo.py:  py store/make_thumbs.py
Each thumbnail: punchier colors, speed lines, the SMASH logo and one big headline. Writes store/thumb_<n>.png.
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = "C:/Windows/Fonts/ariblk.ttf"
W, H = 1920, 1080

THUMBS = [
    # shot, focus x (0..1 of the shot width), headline, headline colors (top, bottom), logo variant
    ("kick.jpg", 0.50, "KICK THEM OFF\nTHE STAGE!", ((255, 235, 80), (255, 120, 30)), "fire"),
    ("launch.jpg", 0.62, "THE MORE DAMAGE,\nTHE FARTHER THEY FLY!", ((120, 255, 255), (70, 150, 255)), "ice"),
    ("punch.jpg", 0.50, "BUILD YOUR\nOWN FIGHTER!", ((255, 120, 200), (255, 220, 60)), "rainbow"),
]


def cover(img, fx):
    """Scale/crop the shot to fill 1920x1080, keeping the action (fx) in frame."""
    s = max(W / img.width, H / img.height)
    img = img.resize((int(img.width * s + 0.5), int(img.height * s + 0.5)), Image.LANCZOS)
    left = int(min(max(img.width * fx - W / 2, 0), img.width - W))
    top = (img.height - H) // 2
    return img.crop((left, top, left + W, top + H))


def punch_up(img):
    img = ImageEnhance.Color(img).enhance(1.35)
    img = ImageEnhance.Contrast(img).enhance(1.15)
    return ImageEnhance.Sharpness(img).enhance(1.3)


def vignette(img):
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    for i in range(60):
        t = i / 60
        d.ellipse([-W * 0.25 + t * W * 0.2, -H * 0.35 + t * H * 0.2, W * 1.25 - t * W * 0.2, H * 1.35 - t * H * 0.2],
                  fill=int(255 * t))
    dark = Image.new("RGB", (W, H), (10, 5, 25))
    return Image.composite(img, dark, mask.filter(ImageFilter.GaussianBlur(40)))


def speed_lines(img, seed):
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    rng = random.Random(seed)
    cx, cy = W * 0.5, H * 0.55
    for _ in range(70):
        a = rng.uniform(0, 2 * math.pi)
        r0 = rng.uniform(0.62, 0.8) * W
        r1 = r0 + rng.uniform(150, 420)
        w = rng.randint(3, 9)
        d.line([(cx + r0 * math.cos(a), cy + r0 * math.sin(a) * 0.62), (cx + r1 * math.cos(a), cy + r1 * math.sin(a) * 0.62)],
               fill=(255, 255, 255, rng.randint(90, 170)), width=w)
    img.alpha_composite(layer)


def gradient_text(text, size, top, bottom, outline=14):
    font = ImageFont.truetype(FONT, size)
    tmp = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    bb = tmp.multiline_textbbox((0, 0), text, font=font, align="center", spacing=6, stroke_width=outline)
    tw, th = int(bb[2] - bb[0] + 40), int(bb[3] - bb[1] + 50)
    pos = (int(20 - bb[0]), int(20 - bb[1]))
    # shadow
    out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    sh = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    ImageDraw.Draw(sh).multiline_text((pos[0] + 8, pos[1] + 12), text, font=font, align="center", spacing=6,
                                      fill=(0, 0, 0, 200), stroke_width=outline, stroke_fill=(0, 0, 0, 200))
    out.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)))
    # outline
    ImageDraw.Draw(out).multiline_text(pos, text, font=font, align="center", spacing=6, fill=(20, 10, 35),
                                       stroke_width=outline, stroke_fill=(20, 10, 35))
    # gradient fill
    mask = Image.new("L", (tw, th), 0)
    ImageDraw.Draw(mask).multiline_text(pos, text, font=font, align="center", spacing=6, fill=255)
    grad = Image.new("RGBA", (tw, th))
    gd = ImageDraw.Draw(grad)
    for y in range(th):
        t = y / th
        gd.line([(0, y), (tw, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,))
    out.paste(grad, (0, 0), mask)
    return out


def build(i, shot, fx, headline, colors, logo_name):
    img = Image.open(os.path.join(HERE, "shots", shot)).convert("RGB")
    img = vignette(punch_up(cover(img, fx))).convert("RGBA")
    speed_lines(img, i)
    logo = Image.open(os.path.join(HERE, f"logo_{logo_name}.png")).convert("RGBA")
    logo = logo.crop(logo.getbbox())
    lw = 560
    logo = logo.resize((lw, int(logo.height * lw / logo.width)), Image.LANCZOS)
    img.alpha_composite(logo, (36, 28))
    # Headline top-right, clear of the fighters (they're in the lower middle of every shot).
    text = gradient_text(headline, 104, colors[0], colors[1])
    max_w = W - lw - 90
    if text.width > max_w:
        text = text.resize((max_w, int(text.height * max_w / text.width)), Image.LANCZOS)
    if i == 2:  # the launched fighter is top-right in this shot: headline goes along the bottom instead
        img.alpha_composite(text, (W - text.width - 30, H - text.height - 20))
    else:
        img.alpha_composite(text, (W - text.width - 30, 24))
    path = os.path.join(HERE, f"thumb_{i}.png")
    img.convert("RGB").save(path)
    print("made", path)


if __name__ == "__main__":
    for i, t in enumerate(THUMBS, 1):
        build(i, *t)
