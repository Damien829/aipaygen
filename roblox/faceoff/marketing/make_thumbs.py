"""SMASH store art, v2: bright action thumbnails (1920x1080) and the game icon (512x512).

Style (what the top Roblox thumbnails do): one big action moment from real gameplay, a low camera,
a slight tilt, an impact burst right where the hit lands, speed lines, and ONE short hook ("KO!",
"150%"). Very little text. All art is SMASH's own (shots are from our game in Studio).

Run:  py marketing/make_thumbs.py     (inputs: marketing/shots/*.jpg, the gold SMASH wordmark)
Writes marketing/thumb_<n>.png and marketing/icon_512.png.
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
STORE = os.path.join(HERE, "..", "store")
FONT = "C:/Windows/Fonts/ariblk.ttf"
W, H = 1920, 1080

# shot, crop centre x (source px), contact point (source px) or None, tilt (deg), hook, hook style, hook spot
THUMBS = [
    ("city_hit.jpg", 930, (945, 405), -4, "150%", "ball", (1530, 250)),
    ("island_launch.jpg", 730, (870, 335), 4, "KO!", "big", (330, 230)),
    ("island_clash.jpg", 880, (885, 350), -3, "1v1!", "big", (1560, 200)),
    ("club_dance.jpg", 868, None, 3, "HANG OUT!", "big", (960, 900)),
]


def punch_up(img):
    img = ImageEnhance.Color(img).enhance(1.32)
    img = ImageEnhance.Contrast(img).enhance(1.12)
    img = ImageEnhance.Brightness(img).enhance(1.04)
    return ImageEnhance.Sharpness(img).enhance(1.6)


def crop_169(img, cx):
    """Full-height 16:9 window around cx, scaled to 1920x1080."""
    cw = int(img.height * 16 / 9)
    left = int(min(max(cx - cw / 2, 0), img.width - cw))
    scale = H / img.height
    return img.crop((left, 0, left + cw, img.height)).resize((W, H), Image.LANCZOS), left, scale


def starburst(layer, cx, cy, radius, seed):
    d = ImageDraw.Draw(layer)
    rng = random.Random(seed)
    for rscale, color in ((1.0, (255, 140, 30, 235)), (0.72, (255, 225, 60, 245)), (0.38, (255, 255, 240, 255))):
        pts = []
        spikes = 14
        for k in range(spikes * 2):
            a = k * math.pi / spikes + rng.uniform(-0.08, 0.08)
            r = radius * rscale * (1.0 if k % 2 == 0 else rng.uniform(0.42, 0.55))
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        d.polygon(pts, fill=color)
    # shards flying out
    for _ in range(16):
        a = rng.uniform(0, 2 * math.pi)
        r0 = radius * rng.uniform(0.9, 1.25)
        r1 = r0 + rng.uniform(40, 110)
        d.line([(cx + r0 * math.cos(a), cy + r0 * math.sin(a)), (cx + r1 * math.cos(a), cy + r1 * math.sin(a))],
               fill=(255, 245, 200, 230), width=rng.randint(5, 11))


def speed_lines(layer, cx, cy, seed, inner=420):
    d = ImageDraw.Draw(layer)
    rng = random.Random(seed)
    for _ in range(90):
        a = rng.uniform(0, 2 * math.pi)
        r0 = rng.uniform(inner, inner + 260)
        r1 = r0 + rng.uniform(220, 600)
        d.line([(cx + r0 * math.cos(a), cy + r0 * math.sin(a)), (cx + r1 * math.cos(a), cy + r1 * math.sin(a))],
               fill=(255, 255, 255, rng.randint(70, 150)), width=rng.randint(3, 10))


def sparkles(layer, seed):
    d = ImageDraw.Draw(layer)
    rng = random.Random(seed)
    colors = [(255, 90, 170), (60, 200, 255), (255, 220, 60), (120, 255, 140)]
    for _ in range(70):
        x, y = rng.uniform(0, W), rng.uniform(0, H * 0.75)
        s = rng.uniform(8, 22)
        c = rng.choice(colors) + (230,)
        d.polygon([(x, y - s), (x + s * 0.35, y - s * 0.35), (x + s, y), (x + s * 0.35, y + s * 0.35),
                   (x, y + s), (x - s * 0.35, y + s * 0.35), (x - s, y), (x - s * 0.35, y - s * 0.35)], fill=c)


def outlined_text(text, size, top, bottom, outline=16):
    font = ImageFont.truetype(FONT, size)
    tmp = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    bb = tmp.textbbox((0, 0), text, font=font, stroke_width=outline)
    tw, th = int(bb[2] - bb[0] + 60), int(bb[3] - bb[1] + 70)
    pos = (int(30 - bb[0]), int(30 - bb[1]))
    out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    sh = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    ImageDraw.Draw(sh).text((pos[0] + 10, pos[1] + 14), text, font=font, fill=(0, 0, 0, 190),
                            stroke_width=outline, stroke_fill=(0, 0, 0, 190))
    out.alpha_composite(sh.filter(ImageFilter.GaussianBlur(7)))
    ImageDraw.Draw(out).text(pos, text, font=font, fill=(25, 15, 45), stroke_width=outline, stroke_fill=(25, 15, 45))
    mask = Image.new("L", (tw, th), 0)
    ImageDraw.Draw(mask).text(pos, text, font=font, fill=255)
    grad = Image.new("RGBA", (tw, th))
    gd = ImageDraw.Draw(grad)
    for y in range(th):
        t = min(1, max(0, (y - pos[1]) / max(1, bb[3] - bb[1])))
        gd.line([(0, y), (tw, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,))
    out.paste(grad, (0, 0), mask)
    return out


def damage_ball(text, size):
    """A glossy red ball with the damage % on it (the game's own launch meter, made big)."""
    s = size
    ball = Image.new("RGBA", (s + 40, s + 40), (0, 0, 0, 0))
    d = ImageDraw.Draw(ball)
    d.ellipse([20, 20, 20 + s, 20 + s], fill=(25, 10, 25, 255))
    d.ellipse([30, 30, 10 + s, 10 + s], fill=(235, 30, 50, 255))
    d.ellipse([50, 42, s * 0.75, s * 0.42], fill=(255, 120, 130, 150))
    font = ImageFont.truetype(FONT, int(s * 0.33))
    bb = d.textbbox((0, 0), text, font=font, stroke_width=8)
    d.text((20 + s / 2 - (bb[2] - bb[0]) / 2 - bb[0], 20 + s / 2 - (bb[3] - bb[1]) / 2 - bb[1]), text, font=font,
           fill=(255, 255, 255), stroke_width=8, stroke_fill=(60, 0, 15))
    return ball


def place(img, piece, center, angle):
    piece = piece.rotate(angle, resample=Image.BICUBIC, expand=True)
    img.alpha_composite(piece, (int(center[0] - piece.width / 2), int(center[1] - piece.height / 2)))


def tilt(img, deg):
    big = img.resize((int(W * 1.09), int(H * 1.09)), Image.LANCZOS).rotate(deg, resample=Image.BICUBIC)
    left, top = (big.width - W) // 2, (big.height - H) // 2
    return big.crop((left, top, left + W, top + H))


def logo(width):
    """The SMASH logo: one bold gold-to-orange wordmark with a dark outline."""
    lg = outlined_text("SMASH", 200, (255, 236, 90), (255, 120, 30), outline=18)
    lg = lg.crop(lg.getbbox())
    return lg.resize((width, int(lg.height * width / lg.width)), Image.LANCZOS)


def build(i, shot, cx, contact, deg, hook, style, spot):
    src = Image.open(os.path.join(HERE, "shots", shot)).convert("RGB")
    img, left, scale = crop_169(src, cx)
    img = punch_up(img).convert("RGBA")
    fx = layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    if contact:
        px, py = (contact[0] - left) * scale, contact[1] * scale
        speed_lines(layer, px, py, i)
        starburst(fx, px, py, 150, i)
    else:
        sparkles(layer, i)
    img.alpha_composite(layer)
    img = tilt(img, deg)
    if style == "ball":
        place(img, damage_ball(hook, 330), spot, 12)
    else:
        size = 230 if len(hook) <= 4 else 150
        place(img, outlined_text(hook, size, (255, 245, 90), (255, 120, 30)), spot, -deg * 2 + 6)
    lg = logo(330)
    img.alpha_composite(lg, (34, H - lg.height - 26))
    path = os.path.join(HERE, f"thumb_{i}.png")
    img.convert("RGB").save(path, optimize=True)
    print("made", path)


def icon():
    src = Image.open(os.path.join(HERE, "shots", "city_hit.jpg")).convert("RGB")
    side = src.height
    cx = 960
    sq = src.crop((cx - side // 2, 0, cx + side // 2, side)).resize((1024, 1024), Image.LANCZOS)
    sq = punch_up(sq).convert("RGBA")
    k = 1024 / side
    layer = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    px, py = (945 - (cx - side // 2)) * k, 405 * k
    speed_lines(layer, px, py, 9, inner=300)
    starburst(layer, px, py, 150, 9)
    sq.alpha_composite(layer)
    lg = logo(820)
    sq.alpha_composite(lg, ((1024 - lg.width) // 2, 1024 - lg.height - 30))
    out = sq.resize((512, 512), Image.LANCZOS)
    path = os.path.join(HERE, "icon_512.png")
    out.convert("RGB").save(path, optimize=True)
    print("made", path)


if __name__ == "__main__":
    for n, t in enumerate(THUMBS, 1):
        build(n, *t)
    icon()
