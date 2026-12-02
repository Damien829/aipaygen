"""Game pass icons (512x512): VIP and Star Boost. Run: py store/make_pass_icons.py"""
import math
import os

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = "C:/Windows/Fonts/ariblk.ttf"


def star(d, cx, cy, ro, ri, fill, outline=None, width=0):
    pts = []
    for i in range(10):
        r = ro if i % 2 == 0 else ri
        a = -math.pi / 2 + i * math.pi / 5
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    d.polygon(pts, fill=fill, outline=outline, width=width)


def bg(inner, outer):
    img = Image.new("RGB", (512, 512))
    px = img.load()
    for y in range(512):
        for x in range(512):
            t = min(1, math.hypot(x - 256, y - 256) / 362)
            px[x, y] = tuple(int(inner[i] + (outer[i] - inner[i]) * t) for i in range(3))
    return img


def label(d, text, y, size, fill):
    font = ImageFont.truetype(FONT, size)
    w = d.textlength(text, font=font)
    d.text(((512 - w) / 2, y), text, font=font, fill=fill, stroke_width=10, stroke_fill=(20, 10, 35))


vip = bg((150, 60, 220), (30, 10, 60))
d = ImageDraw.Draw(vip)
# crown
d.polygon([(116, 300), (136, 150), (196, 230), (256, 120), (316, 230), (376, 150), (396, 300)], fill=(255, 205, 50),
          outline=(20, 10, 35), width=10)
d.rectangle([116, 290, 396, 330], fill=(255, 180, 30), outline=(20, 10, 35), width=10)
for x in (136, 256, 376):
    d.ellipse([x - 16, (120 if x == 256 else 150) - 16, x + 16, (120 if x == 256 else 150) + 16], fill=(255, 90, 140),
              outline=(20, 10, 35), width=6)
label(d, "VIP", 340, 130, (255, 225, 80))
vip.save(os.path.join(HERE, "pass_vip.png"))

boost = bg((40, 120, 230), (8, 20, 60))
d = ImageDraw.Draw(boost)
star(d, 256, 200, 170, 75, (255, 225, 60), (20, 10, 35), 10)
label(d, "2x XP", 340, 110, (255, 240, 120))
boost.save(os.path.join(HERE, "pass_starboost.png"))
print("ok")
