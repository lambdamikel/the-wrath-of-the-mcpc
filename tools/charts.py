"""charts.py -- the README charts as SVG, light and dark.

    python3 tools/charts.py docs/profile-2021.txt docs/profile-2026.txt

speed-*.svg:   steps per second of every version (measured with tools/run.sh)
profile-*.svg: milliseconds per game step by part of the program, the 2021
               BASIC code (JOYFIX, bug fix only) against the fast 2026 BASIC
               (WRATHJOY), from tools/profile.sh with the same bot and seed
"""
import sys, os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
THEMES = {   # reference palette: slots 1-2, surfaces, text inks, recessive grid
    'light': dict(surface='#ffffff', text='#191919', text2='#666666', grid='#e4e4e4',
                  s1='#257de0', s2='#f47230'),
    'dark':  dict(surface='#191919', text='#efefef', text2='#9c9c9c', grid='#333333',
                  s1='#338ced', s2='#e76624'),
}
FONT = "font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Helvetica,Arial,sans-serif"

def bar(x, y, w, h, fill, r=4):
    """horizontal bar from the baseline x, rounded only at its data end"""
    if w <= 0:
        return ''
    r = min(r, w, h / 2)
    return (f'<path d="M{x},{y} H{x + w - r} Q{x + w},{y} {x + w},{y + r} V{y + h - r} '
            f'Q{x + w},{y + h} {x + w - r},{y + h} H{x} Z" fill="{fill}"/>')

def text(x, y, s, fill, size=13, anchor='start', weight='normal'):
    s = s.replace('&', '&amp;').replace('<', '&lt;')
    return (f'<text x="{x}" y="{y}" fill="{fill}" font-size="{size}" text-anchor="{anchor}" '
            f'font-weight="{weight}" style="{FONT}">{s}</text>')

def svg(w, h, body, t):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">'
            f'<rect width="{w}" height="{h}" rx="8" fill="{t["surface"]}"/>{"".join(body)}</svg>\n')

def speed_chart(t):
    rows = [('2021 BASIC (WRATHJOY)', 3.61), ('2026 BASIC, fix only (JOYFIX)', 3.86),
            ('2026 BASIC, fast (WRATHJOY)', 7.64), ('Z80, level 1', 8.35), ('Z80, level 2', 12.52),
            ('Z80, level 3', 16.72), ('Z80, level 4', 25.06)]
    W, left, top, bh, gap = 720, 230, 70, 18, 14
    plotw = W - left - 70
    vmax = 26
    H = top + len(rows) * (bh + gap) + 40
    b = [text(20, 30, 'Game steps per second', t['text'], 17, weight='600'),
         text(20, 52, 'Both drivers move once per step. Measured in MAME on a CPC 464.', t['text2'], 13)]
    for v in range(0, 26, 5):                           # recessive grid
        x = left + plotw * v / vmax
        b.append(f'<line x1="{x}" y1="{top - 6}" x2="{x}" y2="{H - 34}" stroke="{t["grid"]}" stroke-width="1"/>')
        b.append(text(x, H - 16, str(v), t['text2'], 12, 'middle'))
    for i, (name, v) in enumerate(rows):
        y = top + i * (bh + gap)
        b.append(text(left - 12, y + bh - 4, name, t['text'], 13, 'end'))
        w = plotw * v / vmax
        b.append(bar(left, y, w, bh, t['s1']))
        b.append(text(left + w + 8, y + bh - 4, f'{v:.2f}', t['text'], 13))
    return svg(W, H, b, t)

# parts of the program, by BASIC line (the same ranges hold in both versions)
PARTS = [
    ('plot and map update', [(700, 710), (800, 810), (1120, 1420)]),
    ('head timer and its DATA', [(1620, 1780), (2680, 3120)]),
    ('AI random turn', [(1040, 1110)]),
    ('keys', [(515, 620)]),
    ('move and crash test', [(630, 690), (720, 790)]),
    ('eyes and colour timer', [(2000, 2110)]),
    ('AI steering', [(820, 1030)]),
    ('obstacles', [(3580, 3727)]),
]

def read_profile(fn):
    lines = open(fn).read().split('\n')
    steps = int(lines[0].split(',')[1].split()[0])
    t = {}
    for l in lines[1:]:
        if l.strip():
            n, sec = l.split()[:2]
            t[int(n)] = float(sec)
    ms = {}
    for name, ranges in PARTS:
        ms[name] = 1000 * sum(v for n, v in t.items() if any(a <= n <= b for a, b in ranges)) / steps
    return ms, steps, 1000 * sum(t.values()) / steps

def profile_chart(old, new, t):
    parts = sorted(PARTS, key=lambda p: -old[p[0]])      # biggest 2021 cost first
    W, left, top, bh, gap, pair = 720, 200, 96, 13, 2, 16
    plotw = W - left - 80
    vmax = max(max(old.values()), max(new.values())) * 1.05
    H = top + len(PARTS) * (2 * bh + gap + pair) + 10
    b = [text(20, 30, 'Where a game step spends its time in BASIC', t['text'], 17, weight='600'),
         text(20, 52, 'Milliseconds per step, by part of the program. Same bot, same seed.', t['text2'], 13)]
    for i, (label, col) in enumerate((('2021 code (JOYFIX: bug fix only)', t['s1']),
                                      ('2026 fast BASIC (WRATHJOY)', t['s2']))):
        x = 20 + i * 300
        b.append(bar(x, 66, 14, 12, col, 3))
        b.append(text(x + 20, 77, label, t['text'], 13))
    for i, (name, _) in enumerate(parts):
        y = top + i * (2 * bh + gap + pair)
        b.append(text(left - 12, y + bh + 5, name, t['text'], 13, 'end'))
        for j, (vals, col) in enumerate(((old, t['s1']), (new, t['s2']))):
            yy = y + j * (bh + gap)
            w = plotw * vals[name] / vmax
            b.append(bar(left, yy, w, bh, col, 3))
            b.append(text(left + w + 6, yy + bh - 2, f'{vals[name]:.0f}', t['text'], 12))
    b.append(f'<line x1="{left}" y1="{top - 4}" x2="{left}" y2="{H - 12}" stroke="{t["grid"]}" stroke-width="1"/>')
    return svg(W, H, b, t)

if __name__ == '__main__':
    old, s_old, tot_old = read_profile(sys.argv[1])
    new, s_new, tot_new = read_profile(sys.argv[2])
    for mode, t in THEMES.items():
        open(f'{ROOT}/docs/speed-{mode}.svg', 'w').write(speed_chart(t))
        open(f'{ROOT}/docs/profile-{mode}.svg', 'w').write(profile_chart(old, new, t))
    print(f'2021: {s_old} steps, {tot_old:.0f} ms/step   2026: {s_new} steps, {tot_new:.0f} ms/step')
    print('| part of the program | 2021 code | 2026 BASIC |')
    print('|---|---|---|')
    for name, _ in sorted(PARTS, key=lambda p: -old[p[0]]):
        print(f'| {name} | {old[name]:.0f} ms | {new[name]:.0f} ms |')
    print(f'| **whole step** | **{tot_old:.0f} ms** | **{tot_new:.0f} ms** |')
