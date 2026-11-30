"""Find trace glitches in Wrath-of-the-MCPC snapshots.

A trace dot lives on the 4x8 lattice (user coords x%4==0, y%8==0).
Red (pen 1) / green (pen 2) pixels that are off the lattice and not part
of a printed character (eyes, obstacles) are glitches.  A glitch must be
present in two consecutive snapshots of the same game (excludes the
transient XOR teleport laser).
usage: glitch.py DIR [-v]
"""
import sys, glob, os
from collections import Counter
from PIL import Image

X0, Y0 = 64, 37
RED, GREEN = (255, 0, 0), (0, 255, 0)
rom = open(os.path.join(os.environ.get('CPC_ROMS', os.path.expanduser('~/mame-roms')), 'cpc464', 'cpc464.rom'), 'rb').read()
FONT = rom[0x3800:0x4000]
CHARS = [144,145,146,148,152,149,154,158,155,159,202,203,204,205,206,227,230,231,232,233,238]
GLYPH = {}
for ch in CHARS:
    GLYPH[ch] = {(px, r) for r in range(8) for px in range(8) if FONT[ch*8+r] & (0x80 >> px)}

def frame(fn):
    im = Image.open(fn).convert('RGB'); pix = im.load()
    c = Counter(im.getdata())
    blk = c.get((0, 0, 0), 0)
    if not (110000 < blk < 140000):
        return None
    if pix[2, 2] == (0, 0, 0):
        return None
    col = {}
    for L in range(200):
        for p in range(320):
            v = pix[X0 + 2*p, Y0 + L]
            if v == RED: col[(p, L)] = 1
            elif v == GREEN: col[(p, L)] = 2
    return col

def onlat(p, L):
    return p % 2 == 0 and L % 4 == 3

def glitches(col):
    bad = set()
    cells = {}
    for (p, L), c in col.items():
        if not onlat(p, L):
            cells.setdefault((p//8, L//8, c), []).append((p, L))
    for (cx, cy, c), pts in cells.items():
        offs = {(p - cx*8, L - cy*8) for p, L in pts}
        if any(offs <= g for g in GLYPH.values()):
            continue
        bad.update((p, L, c) for p, L in pts)
    return bad

def user(p, L):
    return (2*p, 398 - 2*L)

if __name__ == '__main__':
    d = sys.argv[1]; verbose = '-v' in sys.argv
    fs = sorted(glob.glob(os.path.join(d, 'f*.png')))
    prev = None; prevfn = None; seen = set(); total = 0; nframes = 0; events = []
    for fn in fs:
        col = frame(fn)
        if col is None:
            prev = None; seen = set(); continue
        nframes += 1
        g = glitches(col)
        if prev is not None:
            persist = g & prev
            new = persist - seen
            if new:
                total += len(new)
                events.append((fn, sorted(new)))
                seen |= new
        prev = g
    print(f'{d}: {nframes} game frames, {total} persistent glitch pixels in {len(events)} events')
    if verbose:
        for fn, pts in events:
            print(' ', os.path.basename(fn), [(user(p, L), 'AI' if c == 1 else 'user') for p, L, c in pts][:12])
