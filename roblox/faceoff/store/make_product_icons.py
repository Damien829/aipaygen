"""Developer product icons (512x512), one consistent style:
radial gradient, soft rays, one big centered subject, thick dark outline, drop shadow, no text
(Roblox shows the name and price next to the icon). Coin packs grow by tier so the value reads at a glance.
Run: py store/make_product_icons.py  ->  store/prod_<key>.png
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
S = 512
INK = (24, 12, 40)


def background(inner, outer, ray=(255, 255, 255)):
    img = Image.new("RGB", (S, S))
    px = img.load()
    for y in range(S):
        for x in range(S):
            t = min(1, math.hypot(x - S / 2, y - S / 2) / (S * 0.72))
            px[x, y] = tuple(int(inner[i] + (outer[i] - inner[i]) * t) for i in range(3))
    img = img.convert("RGBA")
    rays = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(rays)
    for i in range(16):
        a0 = i / 16 * 2 * math.pi
        a1 = a0 + math.pi / 16
        d.polygon([(S / 2, S / 2), (S / 2 + 600 * math.cos(a0), S / 2 + 600 * math.sin(a0)),
                   (S / 2 + 600 * math.cos(a1), S / 2 + 600 * math.sin(a1))], fill=ray + (22,))
    img.alpha_composite(rays)
    return img


def shadowed(img, layer, offset=(8, 12)):
    a = layer.split()[3]
    sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sh.paste((0, 0, 0, 150), offset, a)
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(10)))
    img.alpha_composite(layer)


def glow(img, color, r=190, alpha=150):
    g = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(g).ellipse([S / 2 - r, S / 2 - r, S / 2 + r, S / 2 + r], fill=color + (alpha,))
    img.alpha_composite(g.filter(ImageFilter.GaussianBlur(50)))


def coin(d, cx, cy, r, tilt=0.55):
    # a chunky gold coin seen at an angle: edge, face, inner ring, shine, star mark
    h = r * tilt
    d.ellipse([cx - r, cy - h + 10, cx + r, cy + h + 10], fill=(200, 120, 20), outline=INK, width=7)
    d.rectangle([cx - r + 3, cy, cx + r - 3, cy + 10], fill=(200, 120, 20))
    d.ellipse([cx - r, cy - h, cx + r, cy + h], fill=(255, 205, 50), outline=INK, width=7)
    d.ellipse([cx - r * 0.72, cy - h * 0.72, cx + r * 0.72, cy + h * 0.72], outline=(225, 150, 20), width=6)
    d.ellipse([cx - r * 0.55, cy - h * 0.62, cx - r * 0.1, cy - h * 0.3], fill=(255, 245, 190))


def sparkles(d, pts, size=18):
    for x, y in pts:
        d.polygon([(x, y - size), (x + size * 0.28, y - size * 0.28), (x + size, y), (x + size * 0.28, y + size * 0.28),
                   (x, y + size), (x - size * 0.28, y + size * 0.28), (x - size, y), (x - size * 0.28, y - size * 0.28)],
                  fill=(255, 255, 255))


def coins_icon(key, coins, bag=None, chest=False, glow_a=120, n_sparkles=2):
    img = background((70, 40, 160), (15, 8, 40), (255, 220, 120))
    glow(img, (255, 200, 60), alpha=glow_a)
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    if bag:  # a sack, drawn behind the coins
        d.polygon([(256, 118), (210, 150), (140, 260), (130, 360), (170, 420), (342, 420), (382, 360), (372, 260),
                   (302, 150)], fill=(170, 105, 55), outline=INK, width=9)
        d.rectangle([212, 140, 300, 162], fill=(120, 70, 35), outline=INK, width=7)
        d.ellipse([228, 92, 284, 146], fill=(170, 105, 55), outline=INK, width=8)
        coin(d, 256, 300, 62)
    if chest:  # a vault/chest overflowing
        d.rounded_rectangle([110, 230, 402, 420], 22, fill=(120, 70, 200), outline=INK, width=10)
        d.rectangle([110, 300, 402, 324], fill=(255, 200, 60), outline=INK, width=6)
        d.rounded_rectangle([232, 290, 280, 345], 8, fill=(255, 220, 90), outline=INK, width=6)
        d.polygon([(112, 236), (140, 150), (372, 150), (400, 236)], fill=(255, 205, 50), outline=INK, width=9)
    for (x, y, r) in coins:
        coin(d, x, y, r)
    sparkles(d, [(110, 120), (400, 110), (420, 300), (95, 330)][:n_sparkles])
    shadowed(img, layer)
    img.convert("RGB").save(os.path.join(HERE, f"prod_{key}.png"))


def starter():
    img = background((40, 170, 110), (8, 40, 30), (200, 255, 200))
    glow(img, (120, 255, 170))
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle([120, 220, 392, 430], 18, fill=(255, 90, 140), outline=INK, width=10)
    d.rounded_rectangle([100, 170, 412, 238], 14, fill=(255, 120, 165), outline=INK, width=10)
    d.rectangle([236, 172, 276, 428], fill=(255, 215, 60), outline=INK, width=8)
    d.ellipse([170, 100, 254, 176], fill=(255, 215, 60), outline=INK, width=9)
    d.ellipse([258, 100, 342, 176], fill=(255, 215, 60), outline=INK, width=9)
    coin(d, 395, 400, 44)
    sparkles(d, [(110, 110), (420, 140)])
    shadowed(img, layer)
    img.convert("RGB").save(os.path.join(HERE, "prod_Starter.png"))


def second_wind():
    img = background((60, 150, 255), (10, 25, 70), (200, 240, 255))
    glow(img, (150, 230, 255))
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # three hearts (the 3 lives) with a swirl of wind
    for cx, cy, r in ((256, 250, 92), (150, 330, 56), (362, 330, 56)):
        d.ellipse([cx - r, cy - r * 0.9, cx, cy + r * 0.1], fill=(255, 70, 110), outline=INK, width=8)
        d.ellipse([cx, cy - r * 0.9, cx + r, cy + r * 0.1], fill=(255, 70, 110), outline=INK, width=8)
        d.polygon([(cx - r + 4, cy - r * 0.3), (cx + r - 4, cy - r * 0.3), (cx, cy + r)], fill=(255, 70, 110), outline=INK)
        d.line([(cx - r + 6, cy - r * 0.28), (cx, cy + r - 4), (cx + r - 6, cy - r * 0.28)], fill=INK, width=8)
        d.ellipse([cx - r * 0.7, cy - r * 0.7, cx - r * 0.35, cy - r * 0.4], fill=(255, 200, 215))
    for i, y in enumerate((120, 420)):
        d.arc([90, y - 40, 420, y + 40], 200 if i == 0 else 20, 340 if i == 0 else 160, fill=(255, 255, 255), width=12)
    shadowed(img, layer)
    img.convert("RGB").save(os.path.join(HERE, "prod_SecondWind.png"))


def paint(key, fill_fn, inner, outer):
    img = background(inner, outer)
    glow(img, (255, 255, 255), alpha=90)
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # paint bucket with a big splash of the paint on top
    d.polygon([(150, 230), (362, 230), (340, 440), (172, 440)], fill=(215, 220, 235), outline=INK, width=10)
    d.arc([140, 130, 372, 330], 200, 340, fill=INK, width=10)
    paint_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    pd = ImageDraw.Draw(paint_layer)
    blob = [(130, 240), (170, 170), (230, 150), (300, 140), (360, 175), (392, 240), (360, 290), (330, 270), (300, 330),
            (270, 285), (240, 350), (210, 280), (170, 300)]
    pd.polygon(blob, fill=(255, 255, 255, 255))
    mask = paint_layer.split()[3]
    fill = fill_fn()
    layer.paste(fill, (0, 0), mask)
    d.line(blob + [blob[0]], fill=INK, width=9, joint="curve")
    d.ellipse([200, 175, 250, 205], fill=(255, 255, 255, 200))
    sparkles(d, [(100, 120), (420, 110), (430, 360)], 20)
    shadowed(img, layer)
    img.convert("RGB").save(os.path.join(HERE, f"prod_{key}.png"))


def solid(c):
    return lambda: Image.new("RGBA", (S, S), c + (255,))


def gold_fill():
    g = Image.new("RGBA", (S, S))
    d = ImageDraw.Draw(g)
    for y in range(S):
        t = y / S
        d.line([(0, y), (S, y)], fill=(255, int(235 - 90 * t), int(120 - 100 * t), 255))
    return g


def galaxy_fill():
    g = Image.new("RGBA", (S, S))
    d = ImageDraw.Draw(g)
    for y in range(S):
        t = y / S
        d.line([(0, y), (S, y)], fill=(int(120 - 60 * t), int(40 + 20 * t), int(210 - 40 * t), 255))
    rng = random.Random(3)
    for _ in range(60):
        x, y = rng.randint(120, 400), rng.randint(130, 360)
        r = rng.choice((2, 2, 3, 4))
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, 255))
    return g


def rainbow_fill():
    g = Image.new("RGBA", (S, S))
    d = ImageDraw.Draw(g)
    cols = [(255, 70, 90), (255, 150, 40), (255, 225, 50), (70, 220, 110), (60, 170, 255), (170, 90, 255)]
    for x in range(S):
        t = x / S * (len(cols) - 1)
        i = min(int(t), len(cols) - 2)
        f = t - i
        c = tuple(int(cols[i][k] + (cols[i + 1][k] - cols[i][k]) * f) for k in range(3))
        d.line([(x, 0), (x, S)], fill=c + (255,))
    return g


if __name__ == "__main__":
    coins_icon("CoinsXS", [(256, 290, 120)], glow_a=90, n_sparkles=1)
    coins_icon("CoinsS", [(190, 330, 90), (322, 330, 90), (256, 230, 100)], glow_a=110, n_sparkles=2)
    coins_icon("CoinsM", [(160, 390, 62), (352, 390, 62)], bag=True, glow_a=140, n_sparkles=3)
    coins_icon("CoinsL", [(160, 150, 52), (256, 120, 58), (352, 150, 52), (205, 195, 46), (305, 195, 46)], chest=True,
               glow_a=180, n_sparkles=4)
    starter()
    second_wind()
    paint("PaintGold", gold_fill, (120, 80, 20), (35, 20, 5))
    paint("PaintGalaxy", galaxy_fill, (80, 30, 150), (12, 5, 35))
    paint("PaintRainbow", rainbow_fill, (60, 60, 160), (12, 12, 40))
    print("ok")
