"""scr2png.py screen.bin out.png -- decode a 16K mode 1 CPC screen dump (pens 0-3)"""
import sys
from PIL import Image
d = open(sys.argv[1], 'rb').read()
pal = [(0, 0, 0), (255, 64, 64), (64, 255, 64), (96, 128, 255)]
im = Image.new('RGB', (320, 200))
px = im.load()
for y in range(200):
    base = (y // 8) * 80 + (y % 8) * 2048
    for xb in range(80):
        b = d[base + xb]
        for i in range(4):
            pen = ((b >> (7 - i)) & 1) | (((b >> (3 - i)) & 1) << 1)
            px[xb * 4 + i, y] = pal[pen]
im.resize((640, 400), Image.NEAREST).save(sys.argv[2])
