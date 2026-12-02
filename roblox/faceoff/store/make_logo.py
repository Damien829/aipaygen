"""Makes the SMASH logo art for the Roblox store page (original art, our own design).

Run:  py store/make_logo.py
Writes store/icon_<variant>.png (512x512 game icons) and store/logo_<variant>.png (transparent logo for thumbnails).
There are 3 color variants, so the icon/thumbnails can alternate (or be A/B tested in the Creator Hub).
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = "C:/Windows/Fonts/ariblk.ttf"  # Arial Black: heavy, round, readable at tiny sizes

VARIANTS = {
    # name: (letter colors, background inner, background outer, burst color)
    "rainbow": ([(255, 70, 140), (255, 150, 40), (255, 220, 50), (70, 220, 110), (60, 170, 255)],
                (120, 40, 200), (25, 10, 60), (255, 230, 120)),
    "fire": ([(255, 230, 80), (255, 180, 40), (255, 120, 30), (255, 70, 40), (230, 30, 60)],
             (200, 40, 30), (40, 5, 10), (255, 240, 150)),
    "ice": ([(120, 255, 255), (90, 210, 255), (70, 160, 255), (130, 120, 255), (200, 110, 255)],
            (30, 90, 200), (5, 15, 50), (200, 250, 255)),
}


def radial_bg(size, inner, outer):
    w, h = size
    img = Image.new("RGB", size, outer)
    px = img.load()
    cx, cy = w / 2, h / 2
    maxd = math.hypot(cx, cy)
    for y in range(h):
        for x in range(w):
            t = min(1.0, math.hypot(x - cx, y - cy) / maxd) ** 0.9
            px[x, y] = tuple(int(inner[i] + (outer[i] - inner[i]) * t) for i in range(3))
    return img


def burst(img, color, rays=18, alpha=70):
    w, h = img.size
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy = w / 2, h / 2
    r = math.hypot(w, h)
    for i in range(rays):
        a0 = (i / rays) * 2 * math.pi
        a1 = a0 + math.pi / rays
        d.polygon([(cx, cy), (cx + r * math.cos(a0), cy + r * math.sin(a0)), (cx + r * math.cos(a1), cy + r * math.sin(a1))],
                  fill=color + (alpha,))
    img.paste(layer, (0, 0), layer)


def impact_star(d, cx, cy, r_out, r_in, points, fill, outline=None, width=0, rot=0.0):
    pts = []
    for i in range(points * 2):
        rr = r_out if i % 2 == 0 else r_in
        a = rot + i * math.pi / points
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    d.polygon(pts, fill=fill, outline=outline, width=width)


def logo(colors, text_h, tilt=-7):
    """Returns an RGBA image of the word SMASH: per-letter colors, thick outline, drop shadow, slight tilt."""
    font = ImageFont.truetype(FONT, text_h)
    letters = "SMASH"
    widths = [font.getbbox(ch)[2] - font.getbbox(ch)[0] for ch in letters]
    gap = int(text_h * 0.02)
    total = sum(widths) + gap * (len(letters) - 1)
    pad = int(text_h * 0.35)
    W, H = total + pad * 2, int(text_h * 1.6) + pad
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    outline = max(4, text_h // 9)
    x = pad
    for i, ch in enumerate(letters):
        bb = font.getbbox(ch)
        bounce = int(text_h * 0.06) * (1 if i % 2 else -1)  # letters bob up/down: playful
        y = pad + bounce - bb[1]
        # shadow
        sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(sh).text((x - bb[0] + outline // 2, y + outline), ch, font=font, fill=(0, 0, 0, 170),
                                stroke_width=outline, stroke_fill=(0, 0, 0, 170))
        img = Image.alpha_composite(img, sh.filter(ImageFilter.GaussianBlur(outline // 2)))
        d = ImageDraw.Draw(img)
        d.text((x - bb[0], y), ch, font=font, fill=colors[i], stroke_width=outline, stroke_fill=(20, 10, 35))
        # glossy highlight on the top half of each letter
        hl = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(hl).text((x - bb[0], y), ch, font=font, fill=(255, 255, 255, 90))
        mask = Image.new("L", img.size, 0)
        ImageDraw.Draw(mask).rectangle([0, 0, W, y + bb[1] + (bb[3] - bb[1]) * 0.42], fill=255)
        img.paste(hl, (0, 0), Image.composite(hl, Image.new("RGBA", img.size, (0, 0, 0, 0)), mask))
        x += widths[i] + gap
    return img.rotate(-tilt, resample=Image.BICUBIC, expand=True)


def icon(name, colors, inner, outer, burst_color):
    S = 512
    img = radial_bg((S, S), inner, outer)
    burst(img, burst_color, rays=20, alpha=40)
    d = ImageDraw.Draw(img)
    # a big impact star behind the word: "a hit just landed"
    impact_star(d, S / 2, S / 2 + 6, 245, 160, 12, (255, 255, 255), rot=0.12)
    impact_star(d, S / 2, S / 2 + 6, 228, 150, 12, burst_color, rot=0.12)
    impact_star(d, S / 2, S / 2 + 6, 205, 136, 12, (22, 12, 45), rot=0.12)
    # speed sparks
    rng = random.Random(7)
    for _ in range(26):
        a = rng.uniform(0, 2 * math.pi)
        r0 = rng.uniform(170, 210)
        r1 = r0 + rng.uniform(25, 60)
        d.line([(S / 2 + r0 * math.cos(a), S / 2 + r0 * math.sin(a)), (S / 2 + r1 * math.cos(a), S / 2 + r1 * math.sin(a))],
               fill=(255, 255, 255), width=4)
    word = logo(colors, 220)
    word = word.crop(word.getbbox())  # trim the empty margin so it centers truly
    scale = 476 / word.width
    word = word.resize((476, int(word.height * scale)), Image.LANCZOS)
    img = img.convert("RGBA")
    img.alpha_composite(word, ((S - word.width) // 2, (S - word.height) // 2 + 4))
    img.convert("RGB").save(os.path.join(HERE, f"icon_{name}.png"))
    big = logo(colors, 300)
    big.save(os.path.join(HERE, f"logo_{name}.png"))


if __name__ == "__main__":
    for name, (colors, inner, outer, bc) in VARIANTS.items():
        icon(name, colors, inner, outer, bc)
        print("made", name)
