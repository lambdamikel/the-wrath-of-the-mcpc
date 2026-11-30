"""patch.py -- make all 2026 versions from the 2021 listings in original/basic/.

Each edit names a BASIC line number, the text the line must start with
(checked, so a patch never lands on the wrong line) and its replacement
lines. Stage 1 (fixes) -> src/fixonly/, stage 2 (speed) -> src/WRATHJOY.txt and
src/WRATH-LS.txt, stage 3 (machine-code game) -> src/WRATHZ80.txt, src/WRATHZLS.txt.
"""
import re, sys, os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')

def load(fn):
    lines = open(fn, encoding='utf-8').read().split('\n')
    if lines[-1] == '': lines.pop()
    return lines

def num(l):
    return int(re.match(r'\s*(\d+)', l).group(1))

def apply(lines, edits):
    out = list(lines)
    for n, expect, repl in edits:
        idx = [i for i, l in enumerate(out) if num(l) == n]
        if expect is None:                      # insert new lines after line n
            i = idx[0] if idx else max(i for i, l in enumerate(out) if num(l) < n)
            out[i+1:i+1] = repl
            continue
        assert len(idx) == 1, (n, 'missing')
        i = idx[0]
        body = re.sub(r'^\s*\d+ ', '', out[i])
        assert body.startswith(expect), (n, body[:60], expect[:60])
        out[i:i+1] = repl
    nums = [num(l) for l in out]
    assert nums == sorted(nums) and len(set(nums)) == len(nums), 'line order'
    return out

# --- fixes common to both programs -----------------------------------------
COMMON = [
 # the main loop places obstacles itself (requested by timer 2 with ob=1)
 (510, "'", ["510 '", "515 'obstacles are requested by timer 2 (ob=1) and placed here, between steps"]),
 (520, 'k$=INKEY$:IF k$<>"" THEN k=ASC(k$) ELSE k=0:GOTO 640',
       ['520 IF ob THEN GOSUB 3590',
        '525 k$=INKEY$:IF k$<>"" THEN k=ASC(k$) ELSE k=0:GOTO 640']),
 # plot: no DI/EI any more -- no event handler touches x,y,c or the map now
 (1150, 'DI:PLOT x,y,c', ['1150 PLOT x,y,c']),
 (1190, 'IF c=2 THEN 1270', ['1190 IF c<>1 THEN 1270']),
 (1320, 'EI:RETURN', ['1320 RETURN']),
 # timer 3 (head): own variables, never x,y,t of the main loop
 (1670, "'timer 3 handler for head", ["1670 'timer 3 handler for head - own variables hx,hy,hd: never x,y,t of the main loop"]),
 (1700, 'x=VAL(x$):y=VAL(y$)', ['1700 hx=VAL(x$):hy=VAL(y$)']),
 (1710, 'IF x=-1 THEN 1780', ['1710 IF hx=-1 THEN 1780']),
 (1720, 'x3=x*3:y3=y*2.9+2', ['1720 x3=hx*3:y3=hy*2.9+2']),
 (1770, "'head finished - turn of timer 3", ["1770 'head finished - turn off timer 3"]),
 (1780, 't=REMAIN(3):EI:RETURN', ['1780 hd=REMAIN(3):EI:RETURN']),
 # timer 2: only request the obstacle
 (2100, 'IF ROUND(RND(1)*100)<op THEN GOSUB 3590:REM op percent obstacle chance',
        ['2100 IF ROUND(RND(1)*100)<op THEN ob=1:REM op percent obstacle chance, placed by the main loop']),
 # obstacles: map value 3/4 (not 1/2), so the AI's look-ahead dl,dr,du,dd stays its own
 (3610, 'DI:obs=obs+0.5:up=130', ['3610 DI:ob=0:obs=obs+0.5:up=130']),
]
def obstacle_fix(lines):
    out = []
    for l in lines:
        n = num(l)
        if n == 3660:
            assert ':c=1:GOSUB 1160:' in l; l = l.replace(':c=1:GOSUB 1160:', ':c=3:GOSUB 1160:')
        if n == 3690:
            assert ':c=2:GOSUB 1160:' in l; l = l.replace(':c=2:GOSUB 1160:', ':c=4:GOSUB 1160:')
        if n == 1290:
            assert l.startswith('1290 IF c=1 THEN SOUND 132'); l = l.replace('IF c=1 THEN', 'IF c AND 1 THEN', 1)
        out.append(l)
    return out

# --- WRATHJOY only ------------------------------------------------------------
JOY = []

# --- WRATH-LS only --------------------------------------------------------------
LS = [
 # LambdaSpeak is optional: wait up to 5 s for it (any key skips); lsp%=0 -> no speech
 (44, 'GOSUB 9000:OUT &FBEE,&AD', ['44 lsp%=1:GOSUB 9100:IF lsp% THEN GOSUB 9000:OUT &FBEE,&AD']),
 (45, 'GOSUB 9000:OUT &FBEE,&EB', ['45 IF lsp% THEN GOSUB 9000:OUT &FBEE,&EB']),
 # keep lsp% across CLEAR when playing again
 (3800, 'a$=INKEY$:IF a$="y" OR a$="Y" THEN CLEAR:wintro=0:GOTO 60',
  ['3800 a$=INKEY$:IF a$="y" OR a$="Y" THEN 3805 ELSE IF a$="n" OR a$="N" THEN PRINT:PRINT"END OF LINE":PRINT:SOUND 129,0:SOUND 130,0:SOUND 132,0:END ELSE GOTO 3800',
   '3805 IF lsp% THEN CLEAR:lsp%=1:wintro=0:GOTO 60 ELSE CLEAR:wintro=0:GOTO 60']),
 (8025, 'OUT &FBEE,&DF', ['8025 OUT &FBEE,&DF', '8028 IF lsp%=0 THEN RETURN']),
 (9025, 'IF spstop=1 THEN RETURN', ['9025 IF spstop=1 OR lsp%=0 THEN RETURN']),
 (9035, 'IF INP(&FBEE)<>32 THEN 9030 ELSE RETURN',
  ['9035 IF INP(&FBEE)<>32 THEN 9030 ELSE RETURN',
   "9100 '",
   "9110 'detect LambdaSpeak: wait up to 5 s for ready (32), any key skips",
   "9120 '",
   '9130 tsp=TIME',
   '9140 IF INP(&FBEE)=32 THEN RETURN',
   '9150 IF INKEY$<>"" OR TIME-tsp>1500 THEN lsp%=0:RETURN',
   '9160 GOTO 9140']),
 (10030, 'FOR spi=1 TO 3000:NEXT:RETURN', ['10030 IF lsp%=0 THEN RETURN', '10035 FOR spi=1 TO 3000:NEXT:RETURN']),
 # in-game quotes: a tight send loop, the game stalls for a shorter time
 (8210, 'GOSUB 9000:OUT &FBEE,&B1:RETURN',
  ['8210 GOSUB 9000:OUT &FBEE,&B1:RETURN',
   "8300 '",
   "8310 'fast speech output for in-game quotes (called from timer 2, no key check)",
   "8320 '",
   '8330 OUT &FBEE,&DF:FOR spi=1 TO LEN(sp$):WHILE INP(&FBEE)<>32:WEND:OUT &FBEE,ASC(MID$(sp$,spi,1)):NEXT',
   '8340 WHILE INP(&FBEE)<>32:WEND:OUT &FBEE,13:RETURN']),
 (30020, 'IF INP(&FBEE)<>32 THEN RETURN', ['30020 IF lsp%=0 THEN RETURN ELSE IF INP(&FBEE)<>32 THEN RETURN']),
 (30050, '''sp$=":-)1 Why don't you make it easy on yourself.:RETURN''',
  ['''30050 sp$=":-)1 Why don't you make it easy on yourself.":RETURN''']),
]
def ls_text(lines):
    out = []
    for l in lines:
        n = num(l)
        if n in (4075, 4165, 4170, 4190):          # skip the speech when there is no LambdaSpeak
            assert 'GOSUB 8030' in l, n; l = l.replace('GOSUB 8030', 'GOSUB 8028')
        if n == 30027:
            l = l.rstrip()
            assert l.endswith(':GOSUB 8000:RETURN'), n; l = l[:-len(':GOSUB 8000:RETURN')] + ':GOSUB 8330:RETURN'
        if n == 3790:
            assert 'you CPC is free again' in l; l = l.replace('you CPC is free again', 'your CPC is free again')
        out.append(l)
    return out

# --- speed-ups (stage 2): same game rules, fewer statements per step ---------
def replace_range(lines, a, b, first, new):
    """replace BASIC lines a..b (inclusive) by new; line a must start with first"""
    i = [k for k, l in enumerate(lines) if num(l) == a]
    assert i and re.sub(r'^\s*\d+ ', '', lines[i[0]]).startswith(first), (a, first)
    out = [l for l in lines if not a <= num(l) <= b]
    j = next(k for k, l in enumerate(out) if num(l) > b)
    out[j:j] = new
    nums = [num(l) for l in out]
    assert nums == sorted(nums) and len(set(nums)) == len(nums), ('order', a, b)
    return out

def speed(lines, vol):
    L = list(lines)
    # step tables for the four directions; precomputed chances (exact:
    # ROUND(RND(1)*100)<p  <=>  RND(1)<(p-0.5)/100 for integer p)
    L = apply(L, [
     (100, 'op=5', ['100 op=5:REM obstacle chance',
                    '105 pr!=(p-0.5)/100:opr!=(op-0.5)/100']),
     (340, "'", ["340 DIM dx(3),dy(3):dx(0)=4:dx(2)=636:dy(1)=392:dy(3)=8:REM step per direction, wrapped"]),
    ])
    # main loop and plot/map routine
    L = replace_range(L, 490, 1420, "'game main loop", [
     "490 'game main loop - direction 0 = right, 1 = down, 2 = left, 3 = up",
     "500 'no comment lines inside the loop: BASIC spends time on every line it passes",
     "510 'keys: cursors, joystick (8-11), space/X = teleport",
     '515 kk$=CHR$(243)+CHR$(9)+CHR$(241)+CHR$(10)+CHR$(242)+CHR$(8)+CHR$(240)+CHR$(11)+" X"',
     '520 IF ob THEN GOSUB 3590',
     '525 k$=INKEY$:IF k$="" THEN 640',
     '530 n=INSTR(kk$,k$):IF n=0 THEN 640',
     '540 IF n>8 THEN 580',
     '550 nd=(n-1)\\2:IF (nd+2) MOD 4<>dir1 THEN dir1=nd',
     '560 GOTO 640',
     '580 IF tele2=0 THEN SOUND 130,800,300,15,8,9:GOTO 640 ELSE tele2=tele2-1:xa=x2:ya=y2',
     '600 x2=ROUND(RND(1)*80)*8 MOD 640:y2=ROUND(RND(1)*50)*8 MOD 400',
     '610 IF TEST(x2,y2)=1 OR TEST(x2,y2)=2 THEN 600 ELSE dir1=ROUND(RND(1)*3)',
     '620 up=129:xb=15*16+8:yb=16*16+8:GOSUB 3340:xa=24*16+8:ya=16*16+8:xb=x2:yb=y2:GOSUB 3340',
     '640 x2=(x2+dx(dir1)) MOD 640:y2=(y2+dy(dir1)) MOD 400',
     '690 ON TEST(x2,y2) GOTO 3724,3724',
     '710 PLOT x2,y2,2:x0=x2\\16:y0=y2\\16:IF m(x0,y0)=0 THEN c=2:GOSUB 1170',
     '730 x1=(x1+dx(dir)) MOD 640:y1=(y1+dy(dir)) MOD 400',
     '780 ON TEST(x1,y1) GOTO 3727,3727',
     '800 PLOT x1,y1,1:x0=x1\\16:y0=y1\\16:IF m(x0,y0)=0 THEN c=1:GOSUB 1170',
     '820 IF dir=0 THEN dcur=dr ELSE IF dir=2 THEN dcur=dl ELSE IF dir=3 THEN dcur=du ELSE dcur=dd',
     '830 IF dcur>=4 THEN 1050',
     '850 dir0=dir',
     '860 IF dir<>0 THEN 890',
     '870 IF du > dr AND du > dd THEN dir=3 ELSE IF dd > dr THEN dir=1',
     '880 GOTO 970',
     '890 IF dir<>2 THEN 920',
     '900 IF du > dl AND du > dd THEN dir=3 ELSE IF dd > dl THEN dir=1',
     '910 GOTO 970',
     '920 IF dir<>1 THEN 950',
     '930 IF dl > dd AND dl > dr THEN dir=2 ELSE IF dr > dd THEN dir=0',
     '940 GOTO 970',
     '950 IF dl > du AND dl > dr THEN dir=2 ELSE IF dr > du THEN dir=0',
     '970 IF NOT(dir=dir0 AND dcur <= 1) THEN 520',
     '990 IF tele1=0 THEN SOUND 130,1000,300,15,8,9:GOTO 520 ELSE xa=x1:ya=y1:tele1=tele1-1',
     '1000 x1=ROUND(RND(1)*80)*8 MOD 640:y1=ROUND(RND(1)*50)*8 MOD 400',
     '1010 IF TEST(x1,y1) THEN 1000 ELSE dir=ROUND(RND(1)*3)',
     '1020 up=132:xb=15*16+8:yb=16*16+8:GOSUB 3340:xa=24*16+8:ya=16*16+8:xb=x1:yb=y1:GOSUB 3340',
     '1030 GOTO 520',
     '1050 IF RND(1)>=pr! THEN 520',
     '1060 dir0=dir:IF RND(1)<0.495 THEN dir=(dir+1) MOD 4 ELSE dir=(dir+3) MOD 4',
     '1070 IF dir=0 AND dr < dcur THEN dir=dir0:GOTO 520',
     '1080 IF dir=2 AND dl < dcur THEN dir=dir0:GOTO 520',
     '1090 IF dir=1 AND dd < dcur THEN dir=dir0:GOTO 520',
     '1100 IF dir=3 AND du < dcur THEN dir=dir0:GOTO 520',
     '1110 GOTO 520',
     "1120 'enter cell x,y as visited with map value c (the main loop plots itself and enters at 1170)",
     "1130 'm: visited cells. ml,mr,mu,md: distance 1 or 2 to the next visited cell left/right/up/down, 0 = free (9)",
     '1160 x0=x\\16:y0=y\\16:IF m(x0,y0) THEN RETURN',
     '1170 m(x0,y0)=c:IF c<>1 THEN 1190',
     '1180 dl=ml(x0,y0):dr=mr(x0,y0):du=mu(x0,y0):dd=md(x0,y0):IF dl=0 THEN dl=9',
     '1182 IF dr=0 THEN dr=9',
     '1184 IF du=0 THEN du=9',
     '1186 IF dd=0 THEN dd=9',
     f'1190 IF c AND 1 THEN SOUND 132,800+x2+y2,100,{vol} ELSE SOUND 129,800+x1+y1,100,{vol}',
     '1200 ml((x0+1) MOD 40,y0)=1:mr((x0+39) MOD 40,y0)=1:mu(x0,(y0+24) MOD 25)=1:md(x0,(y0+1) MOD 25)=1',
     '1210 xr=(x0+2) MOD 40:IF ml(xr,y0)=0 THEN ml(xr,y0)=2',
     '1220 xr=(x0+38) MOD 40:IF mr(xr,y0)=0 THEN mr(xr,y0)=2',
     '1230 yu=(y0+23) MOD 25:IF mu(x0,yu)=0 THEN mu(x0,yu)=2',
     '1240 yu=(y0+2) MOD 25:IF md(x0,yu)=0 THEN md(x0,yu)=2',
     '1250 RETURN',
    ])
    # collision targets (ON TEST(..) GOTO: pen 1 or 2 = crash, 0 or 3 = go on)
    L = apply(L, [
     (3720, 'RETURN', ['3720 RETURN', '3724 DI:t=2:GOTO 3730', '3727 DI:t=1:GOTO 3730']),
    ])
    # head/eye/title DATA: numbers instead of strings ("origin,," -> "-2,0,")
    L = [l.replace('origin,,', '-2,0,') if ' DATA ' in l else l for l in L]
    L = apply(L, [
     (1480, 'READ x$,y$:IF x$="origin"', ['1480 READ x,y:IF x=-2 THEN READ ox!,oy!:lx=ox!*3:ly=oy!*2.9+2:GOTO 1480']),
     (1490, 'x=VAL(x$):y=VAL(y$)', []),
     (1690, 'READ x$,y$:IF x$="origin"', ['1690 READ hx,hy:IF hx=-2 THEN READ ox!,oy!:lx=ox!*3:ly=oy!*2.9+2:GOTO 1690']),
     (1700, 'hx=VAL(x$):hy=VAL(y$)', []),
     (2320, 'READ x$,y$:IF x$="origin"', ['2320 READ x,y:IF x=-2 THEN READ ox!,oy!:lx=ox!*3:ly=oy!*2.9:GOTO 2320']),
     (2330, 'x=VAL(x$):y=VAL(y$)', []),
     (1670, "'timer 3 handler for head", ["1670 'timer 3 handler for head - own variables hx,hy,hd,ox!,oy!: never x,y,t of the main loop"]),
    ])
    # timer 2: no CR/LF after the eyes, precomputed obstacle chance
    out = []
    for l in L:
        n = num(l)
        if n == 2090:
            assert l.rstrip().endswith('LOCATE 16,9:PRINT e$:LOCATE 25,9:PRINT e$'), l
            l = l.rstrip()[:-len('LOCATE 16,9:PRINT e$:LOCATE 25,9:PRINT e$')] + 'LOCATE 16,9:PRINT e$;:LOCATE 25,9:PRINT e$;'
        if n == 2100:
            assert l.startswith('2100 IF ROUND(RND(1)*100)<op THEN ob=1'), l
            l = '2100 IF RND(1)<opr! THEN ob=1'
        if n == 2070:
            assert l.startswith("2070 'timer 2 handler"), l
            l = "2070 'timer 2 handler: colour, eyes, and with op percent chance an obstacle request (ob=1, placed by the main loop)"
        out.append(l)
    assert not any('origin' in l and 'DATA' in l for l in out)
    return out

# --- machine-code game (stage 3): BASIC keeps intro, title, music, end ----
def delete(lines, a, b):
    out = [l for l in lines if not a <= num(l) <= b]
    assert len(out) < len(lines), ('nothing to delete', a, b)
    return out

def check_refs(lines, name):
    nums = {num(l) for l in lines}
    bad = []
    for l in lines:
        body = re.sub(r'"[^"]*"', '""', l)              # not inside strings
        body = re.split(r"\bREM\b|'", body, 1)[0] if not re.match(r"\s*\d+ '", l) else ''
        if ' DATA ' in body: continue
        for m in re.finditer(r'(GOTO|GOSUB|THEN|ELSE|RESTORE)\s+(\d+(?:\s*,\s*\d+)*)', body):
            for t in re.findall(r'\d+', m.group(2)):
                if int(t) not in nums: bad.append((num(l), int(t)))
    assert not bad, (name, 'dangling line references', bad)

def hybrid(lines, ls):
    L = list(lines)
    vol = 13 if ls else 15
    L = apply(L, [
     (40 if not ls else 48, "'", [f"{40 if not ls else 48} '",
        '49 MEMORY &77FF:LOAD"WRATHZ80.BIN",&7800:REM the game itself, see line 280']),
    ])
    L = delete(L, 80, 110)
    L = apply(L, [(70, 'GOSUB 3430', [next(l for l in L if num(l) == 70),
        "80 'teleports (3), AI turns (5%), obstacles (5%, max 6 long) are set in the machine code"])])
    L = replace_range(L, 270, 1250, "'map arrays for AI driver", [
     "270 '",
     "280 'the game is machine code: WRATHZ80.BIN at &7800 (maps at &9000)",
     "290 '&7804: speed level 1-4 (kept over CLEAR), &7805: LambdaSpeak, &7806: volume",
     "300 '&7803: result t, 1 = MCPC crashed, 2 = player crashed, 0 = ESC",
     "310 '",
     '370 RANDOMIZE TIME',
     f'380 POKE &7805,{"lsp%" if ls else 0}:POKE &7806,{vol}:CALL &7800:t=PEEK(&7803):IF t=0 THEN END',
     '390 spstop=2:GOTO 3730' if ls else '390 GOTO 3730',
    ])
    L = delete(L, 1620, 1780)                  # timer 3, the head
    L = delete(L, 2000, 2110)                  # timer 2, eyes and obstacles
    L = delete(L, 3340, 3420)                  # teleport laser
    L = delete(L, 3580, 3727)                  # obstacles, crash targets
    if ls:
        L = delete(L, 8300, 8340)              # in-game taunt sender
        L = delete(L, 30000, 30155)            # the taunts
    # grid challenge level (speed): keys 1-4 at the end of the story and at "one more round"
    L = apply(L, [
     (4180, 'PEN 3:PRINT"END OF LINE":PEN 1:PRINT"Press any key to transfer to the grid: "',
      ['4180 PEN 3:PRINT"END OF LINE":PEN 1:PRINT"Select grid challenge level (1-4): ";CHR$(143);']),
    ])
    L2 = []
    for l in L:
        n = num(l)
        if n == 4170 and ls:
            assert 'sp$="Press any key to transfer to the grid."' in l, l
            l = l.replace('Press any key to transfer to the grid.', 'Select your grid challenge level, one to four.')
        if n == 4190:
            m = re.match(r'4190 a\$=INKEY\$:IF a\$="" THEN 4190 ELSE (.*)$', l.rstrip())
            assert m, l
            L2 += ['4190 a$=INKEY$:IF a$="" THEN 4190',
                   '4195 IF a$>="1" AND a$<="4" THEN POKE &7804,VAL(a$)',
                   '4196 ' + m.group(1)]
            continue
        if n == 3800:
            assert l.startswith('3800 a$=INKEY$:IF a$="y"'), l
            l = l.rstrip().replace('3800 a$=INKEY$:', '3800 ', 1)
            assert l.endswith('ELSE GOTO 3800'), l
            l = l[:-len('GOTO 3800')] + 'GOTO 3798'
            L2 += ['3795 PRINT"Or 1-4: once more at that level (now"+STR$(PEEK(&7804))+")"',
                   '3798 a$=INKEY$:IF a$>="1" AND a$<="4" THEN POKE &7804,VAL(a$):a$="y"']
        L2.append(l)
    L = L2
    nums = [num(l) for l in L]
    assert nums == sorted(nums) and len(set(nums)) == len(nums), 'order'
    return L

def write(fn, lines):
    open(fn, 'w', encoding='utf-8').write('\n'.join(lines) + '\n')

os.makedirs(f'{ROOT}/src/fixonly', exist_ok=True)
joy = obstacle_fix(apply(load(f'{ROOT}/original/basic/WRATHJOY.txt'), COMMON + JOY))
write(f'{ROOT}/src/fixonly/WRATHJOY.txt', joy)
ls = ls_text(obstacle_fix(apply(load(f'{ROOT}/original/basic/WRATH-LS.txt'), COMMON + LS)))
write(f'{ROOT}/src/fixonly/WRATH-LS.txt', ls)
fjoy = speed(joy, 15)
write(f'{ROOT}/src/WRATHJOY.txt', fjoy)
fls = speed(ls, 13)
write(f'{ROOT}/src/WRATH-LS.txt', fls)
zjoy = hybrid(fjoy, False)
write(f'{ROOT}/src/WRATHZ80.txt', zjoy)
zls = hybrid(fls, True)
write(f'{ROOT}/src/WRATHZLS.txt', zls)
for fn, l in (('fixonly/WRATHJOY', joy), ('fixonly/WRATH-LS', ls), ('WRATHJOY', fjoy), ('WRATH-LS', fls), ('WRATHZ80', zjoy), ('WRATHZLS', zls)):
    check_refs(l, fn)
    print(fn, len(l), 'lines, longest', max(len(x) for x in l))
