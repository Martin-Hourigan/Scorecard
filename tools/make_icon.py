"""The app icon: python tools/make_icon.py
A 32x32 pixel picture (a die on a scorecard) scaled up whole into icon.png
and the Android adaptive layers icon_fg.png / icon_bg.png."""
import os
from PIL import Image

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/'
N = 32
BG = (0x3a, 0x26, 0x18, 255)
PAPER = (0xe9, 0xdf, 0xc6, 255)
RULE = (0xb9, 0xc4, 0xc9, 255)
INK = (0x2b, 0x23, 0x20, 255)
DIE = (0xf2, 0xe8, 0xd1, 255)
DIE_D = (0xc8, 0xbb, 0x9c, 255)
RED = (0xa8, 0x32, 0x2b, 255)
px = {}


def put(x, y, c):
    if 0 <= x < N and 0 <= y < N:
        px[(x, y)] = c


for y in range(4, 29):  # the scorecard, a little crooked lines
    for x in range(3, 21):
        put(x, y, PAPER)
for y in range(9, 28, 4):
    for x in range(4, 20):
        put(x, y, RULE)
for x in range(5, 12):
    put(x, 6, INK)
for x in range(5, 10):
    put(x, 15, INK)
for y in range(12, 29):  # the die, a side showing below it
    for x in range(13, 30):
        put(x, y, DIE if y < 27 else DIE_D)
for (cx, cy) in [(16, 15), (26, 15), (21, 19), (16, 23), (26, 23)]:
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if abs(dx) + abs(dy) < 2:
                put(cx + dx, cy + dy, RED if (cx, cy) == (21, 19) else INK)


def art(bg):
    im = Image.new('RGBA', (N, N), BG if bg else (0, 0, 0, 0))
    for (x, y), c in px.items():
        im.putpixel((x, y), c)
    return im


def scaled(size, k, bg):
    im = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    a = art(bg).resize((N * k, N * k), Image.NEAREST)
    o = (size - N * k) // 2
    im.alpha_composite(a, (o, o))
    return im


scaled(192, 6, True).save(R + 'icon.png')
scaled(432, 8, False).save(R + 'icon_fg.png')
Image.new('RGBA', (432, 432), BG).save(R + 'icon_bg.png')
