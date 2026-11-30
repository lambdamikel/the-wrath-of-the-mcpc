"""Count orphan trace dots: red/green pixels with no same-colour pixel within
one trace step (4 units horizontally / 8 vertically) and not part of a
printed character.  A trace point plotted "off track" shows up as one.
Reports per game (last frame of each game, orphan must be in the frame
before it too, which drops the transient teleport laser and fresh
teleport starts).
usage: orphans.py DIR [-v]
"""
import sys, glob, os
sys.path.insert(0, os.path.dirname(__file__))
import glitch

def char_cells(col):
    """cells whose pixels of one colour match >= 70% of a glyph"""
    cells = {}
    for (p, L), c in col.items():
        cells.setdefault((p//8, L//8, c), set()).add((p % 8, L % 8))
    ok = set()
    for k, offs in cells.items():
        for g in glitch.GLYPH.values():
            if len(g & offs) >= 0.7 * len(g) and len(offs - g) <= 4:
                ok.add(k); break
    return ok

def orphans(col):
    cc = char_cells(col)
    out = set()
    for (p, L), c in col.items():
        if (p//8, L//8, c) in cc: continue
        lonely = True
        for dp in range(-2, 3):
            for dL in range(-4, 5):
                if (dp or dL) and col.get((p+dp, L+dL)) == c:
                    lonely = False; break
            if not lonely: break
        if lonely: out.add((p, L, c))
    return out

if __name__ == '__main__':
    d = sys.argv[1]; verbose = '-v' in sys.argv
    fs = sorted(glob.glob(os.path.join(d, 'f*.png')))
    games = []; cur = []
    for fn in fs:
        col = glitch.frame(fn)
        if col is None:
            if cur: games.append(cur); cur = []
            continue
        cur.append((fn, col))
    if cur: games.append(cur)
    tot = 0; secs = 0.0; dots = 0
    for g in games:
        if len(g) < 3: continue
        fn, col = g[-2]          # skip the crash frame itself
        o = orphans(col) & orphans(g[-3][1])
        tot += len(o); dots += len(col)
        secs += (len(g)) * 0.5
        if verbose and o:
            print(' ', os.path.basename(fn), sorted((glitch.user(p, L), 'AI' if c == 1 else 'user') for p, L, c in o))
    print(f'{os.path.basename(d)}: {len(games)} games, {secs:.0f}s of play, {dots} coloured px at game ends, {tot} orphan dots')
