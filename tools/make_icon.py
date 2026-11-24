"""Draws icon.png: Pip on a paper square. Run: python3 tools/make_icon.py (from the project folder)."""
from PIL import Image

BODY = [
    "..kkkkkk..",
    ".kyyyyyyk.",
    "kwwwwwwwwk",
    "kwwwwwwwwk",
    "kwwwwkwkwk",
    "kwwwwkwkwk",
    "kwwwwwwwwk",
    "kwwwwwwwwk",
    ".kwwwwwwk.",
    "..kkkkkk..",
]
COLORS = {'k': (35, 34, 46), 'w': (255, 255, 255), 'y': (242, 193, 78)}
PAPER = (246, 241, 227)
S, SCALE = 64, 5

img = Image.new('RGB', (S, S), PAPER)
off = (S - 10 * SCALE) // 2
for y, row in enumerate(BODY):
    for x, ch in enumerate(row):
        if ch in COLORS:
            for dy in range(SCALE):
                for dx in range(SCALE):
                    img.putpixel((off + x * SCALE + dx, off + y * SCALE + dy), COLORS[ch])
for i in range(S):
    for t in range(2):
        for p in ((i, t), (i, S - 1 - t), (t, i), (S - 1 - t, i)):
            img.putpixel(p, COLORS['k'])
img.save('icon.png')
