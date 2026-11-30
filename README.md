# The Wrath of the MCPC

*Defeat the Quantum AI of the MCPC to regain control over your CPC!*

A game for the Amstrad / Schneider CPC by **LambdaMikel** (Michael Wessel),
written in 2021 in pure Locomotive BASIC 1.0 for the
[#CPCRetroDev 2021](https://itch.io/jam/cpcretrodev2021) contest, where it
**won the special prize for the Best AI**. In 2026 it got a bug fix, a
twice as fast BASIC version and a Z80 machine-code version with four
challenge levels.

![Title screen](docs/title.png)
![A game in the Z80 version: the MCPC's head materialises while you drive](docs/game.png)

- Play: [`dsk/wrath.dsk`](dsk/wrath.dsk) (CPC 464 with disc drive, 664 or 6128)
- itch.io page: <https://lambdamikel.itch.io/the-wrath-of-the-mcpc>
- Contest entry: <https://itch.io/jam/cpcretrodev2021/rate/1254250>
- The 2021 release as shipped: [`original/`](original/)

## The game

Your CPC has been infested by the MCPC. To get it released, you have to
defeat the MCPC in "the games" on the torus: you and the MCPC's best
driving program race across a wrap-around grid, each leaving a dotted
trace. Whoever crashes into a trace, an obstacle the MCPC drops onto the
grid, or the MCPC's deadly eyes loses. You can teleport three times per
game. The MCPC's driver steers with look-ahead maps of the free space
around it, turns at random now and then, and teleports out of dead ends.
While you play, the MCPC's wire-frame head slowly materialises on the
grid.

Controls: cursor keys or joystick, space or fire to teleport. No
180-degree turns.

The game is inspired by TRON and the Atari-era light cycle games, but
differs from them: teleportation, the torus, the MCPC's obstacles, dotted
traces, and with [LambdaSpeak](https://github.com/lambdamikel/LambdaSpeak)
the MCPC talks to you.

## #CPCRetroDev 2021

[#CPCRetroDev](https://itch.io/jam/cpcretrodev2021) is the yearly Amstrad
CPC game development contest of the University of Alicante. The 2021
edition ran from 15 October to 2 November 2021 and had 37 entries. The
Wrath of the MCPC won the **special prize for the Best AI**, and in the
[results](https://itch.io/jam/cpcretrodev2021/results) it ranked 8th
overall, 5th in Technical Development, 8th in Music & Sound Effects and
9th in Playability.

After the contest, two updates followed in November 2021: joystick
support and small fixes (`WRATHJOY.BAS`, 23 November), and speech output
on a LambdaSpeak 1.95, [III](https://github.com/lambdamikel/LambdaSpeak3)
or [FS](https://github.com/lambdamikel/LambdaSpeak-FS) (`WRATH-LS.BAS`,
26 November). The contest version is in `original/.../dsk/old/`.

## What is on the disc

`RUN"` one of these:

| program | |
|---|---|
| `WRATHZ80` | the game in Z80 machine code, grid challenge levels 1-4, joystick, all four songs |
| `WRATHZLS` | the same with LambdaSpeak speech (optional), two songs |
| `WRATHJOY` | BASIC, glitch fixed, about twice as fast, joystick, all four songs |
| `WRATH-LS` | the same with LambdaSpeak speech (optional), two songs |
| `JOYFIX` | BASIC, glitch fixed only, original speed |
| `LSFIX` | the same with LambdaSpeak speech (optional) |

`WRATHZ80.BIN` is the machine code the two Z80 loaders use. The
LambdaSpeak versions now also run without a LambdaSpeak: they wait up to
5 seconds for it at start (any key skips the wait), then play silently.

## The 2026 update

The update was made with [Claude Code](https://claude.com/claude-code),
working on the original tokenised BASIC files from the 2021 disc. All of
it was tested on an emulated CPC 464 with a DDI-1 disc drive in
[MAME](https://www.mamedev.org/), driven by Lua scripts: a bot that plays
the game, screenshots analysed pixel by pixel, the sound chip and sound
queue logged, and a profiler that times every BASIC line. The listings
are tokenised by the emulated CPC itself (`LOAD` the ASCII listing, copy
the program out of RAM), so every `.BAS` file on the disc is exactly what
a real CPC makes of the source. Re-tokenising the unmodified 2021 listing
this way gives the original file back, byte for byte apart from BASIC's
own variable type tags.

### 1. The trace glitch: a race condition

Now and then a point was missing from a trace, and a dot appeared
somewhere else instead, in the bottom left corner of the screen.

Locomotive BASIC runs `EVERY`/`AFTER` event handlers **between any two
statements** of the main program, and all variables are global. The head
of the MCPC is drawn by a timer handler (`EVERY 20,3 GOSUB 1680`) that
used `x` and `y` as scratch variables: `x=VAL(x$):y=VAL(y$)`. The main
loop used the same names to pass the position of a trace point to its
plot routine:

```
800 x=x1:y=y1:c=1:GOSUB 1120      ' set the point to plot ...
1150 DI:PLOT x,y,c                ' ... and DI only three statements later
```

When the timer fired between line 800 and the `DI`, `PLOT` drew the trace
point at a raw point of the head data, such as (43,102) or (21,116): in
the bottom left corner, because the head handler scales and mirrors those
values only afterwards. The real point went missing, and the AI's map
marked the wrong cell. It happened rarely because a `RETURN` without `EI`
kept interrupts off most of the time; the race was only open for a few
statements after each `EI`.

In simple terms: two parts of the program shared one notepad. The main
loop wrote an address on it, turned away for a moment, the timer wrote
its own address over it, and the main loop then delivered to the wrong
address.

The same sharing caused three less visible bugs. The second timer
(colours, eyes, obstacles) placed obstacles itself through the same plot
routine, which overwrote `x`, `y`, `c` and, for horizontal obstacles, the
AI's look-ahead distances `dl`, `dr`, `du`, `dd`. An `EI` inside that
routine let the head timer change `x`/`y` between two obstacle cells, so an
obstacle could end up in the wrong map cell and the AI wouldn't see it.
And the head timer's `t=REMAIN(3)` could hit the main loop's crash test
`t=TEST(..):IF t=1 OR t=2`.

The fix: the head handler uses its own variables (`hx`, `hy`, `hd`), and
the timer only *requests* an obstacle (`ob=1`), which the main loop then
places between two steps. Obstacles are entered into the map with their
own values, so the AI's look-ahead stays its own. With no handler touching
the main loop's variables any more, the `DI`/`EI` in the plot routine are
gone too.

Measured with the bot, about 6.5 minutes of play per run:

| | games | stray dots at head coordinates |
|---|---|---|
| `WRATHJOY` 2021 | 51 | 22 |
| `WRATHJOY` fixed | 48 | **0** |
| `WRATH-LS` 2021 | 50 | 5 |
| `WRATH-LS` fixed | 45 | **0** |

(The music `EVERY` was not involved: it only plays in the intro and on the
game-over screen. In the game there is the drone of the cell sounds and
the effects.)

### 2. Twice as fast in BASIC

A profiler (`tools/profile.sh`) charges the emulated time between two
reads of the program text to the BASIC line being read. In a game, 46% of
the time went into the plot and map-update routine, 12% into the head
timer, 8% into the AI's random-turn check and 7% into the key handling.
Each statement costs about 0.5-3 ms; comment lines inside the loop cost
about 3 ms per pass, and a trailing `REM` on an `IF` line costs time
whenever the `IF` is false. The new version executes fewer statements for
the same game:

- The look-ahead distances can only be 1 or 2, so "set to *d* if empty or
  farther" becomes `=1` for *d*=1 and `IF ..=0 THEN ..=2` for *d*=2, with the
  wrap-around done by `MOD` in place of `GOSUB 1340` twice with eight index
  statements each.
- `PLOT` and the visited-cell test are inline in the main loop; only a new
  cell calls the map routine.
- `ROUND(RND(1)*100)<p` is exactly `RND(1)<(p-0.5)/100`. When no random
  turn is rolled (95% of the time), four checks that cannot trigger are
  skipped. RND is called the same number of times as before.
- A step table for the moves, `ON TEST(x,y) GOTO` for the crash test, one
  `INSTR` on a key table instead of four compound `IF`s, no comment lines
  inside the loop.
- The head, eye and title DATA use `-2,0` instead of `origin,,`, so `READ`
  is numeric and needs no `VAL` and makes no string garbage. The finished
  title head and the eyes are byte-identical in screen RAM to the
  string version.

| | steps/s 2021 | steps/s now | free memory in a game |
|---|---|---|---|
| `WRATHJOY` | 3.61 | **7.64** | 1214 → 2419 bytes |
| `WRATH-LS` | 3.40 | **7.10** | |

The game rules are unchanged, but everything moves twice as fast, so it
is harder. `JOYFIX` and `LSFIX` keep the 2021 pace.

### 3. The Z80 version

BASIC still does the intro, the story, the laser title, the music, the
end screens and the LambdaSpeak setup. The game itself (the old BASIC
lines 380-1250, both timer handlers, the teleport laser and the
obstacles) is [`asm/wrath.asm`](asm/wrath.asm), about 4.4 KB at `&7800`,
with its maps (5 x 1000 bytes) at `&9000`. BASIC loads it with
`MEMORY &77FF:LOAD"WRATHZ80.BIN",&7800`, starts a game with `CALL &7800`,
and reads the result from `&7803` (1: the MCPC crashed, 2: you crashed,
0: ESC). `&7804` holds the grid challenge level, so it survives `CLEAR`.

![End of the story: choose the grid challenge level](docs/story.png)

- **Challenge levels.** The story ends with "Select grid challenge level
  (1-4)"; the game-over prompt offers "1-4: once more at that level".
  The levels are 8.3, 12.5, 16.7 and 25 steps per second (measured: 8.35,
  12.52, 16.72, 25.06), level 1 being about the speed of the fast BASIC
  version.
- **No `EVERY`, no races.** One loop wakes on every 300 Hz firmware tick
  (`HALT`), reads the firmware clock and does what is due, in a fixed
  order: a head segment every 20 frames (was `EVERY 20,3`), colours, eyes
  and the 5% obstacle chance every 30 frames (was `EVERY 30,2`), an
  obstacle cell every 3 frames, a step every 6/4/3/2 frames. Nothing can
  interrupt anything halfway.
- **The same game.** Same rules and AI, same step sizes, dotted traces,
  teleports with the XOR laser, growing obstacles, sounds and envelopes
  (BASIC's `ENV`/`ENT` stay in force). Keys are read with `KM READ CHAR`,
  which is what `INKEY$` reads: same key buffer, same joystick characters.
  RND is a 16-bit xorshift; every `ROUND(RND(1)*n)` keeps its distribution.
- **A pixel-identical head.** `tools/headx.sh` lets the CPC compute every
  head segment with BASIC's own floating point (`*2.9`, rounding);
  `tools/gen.py` turns that into a table. All 3424 head pixels the machine
  code had drawn after 116 of 156 segments lie exactly on the head the
  BASIC game draws.
- **No stalls.** Obstacles appear one cell every 3 frames and the MCPC's
  taunts go to the LambdaSpeak one character per tick, while the game
  runs. Only the teleport laser pauses the game, as it always did.

The longest pause between two steps is 0.07-0.15 s, depending on the
level. In 13 minutes of long games, played by a bot that steers away from
traces using the game's own map, no stray dot appeared.

### 4. LambdaSpeak

- The LambdaSpeak versions detect the LambdaSpeak (up to 5 seconds, any
  key skips) and play without speech if there is none. The flag survives
  "play again" (`CLEAR`).
- The taunts during a game were sent from inside the timer handler, which
  froze the game until the whole sentence was out. In BASIC a tighter
  send loop cuts that by about 40% (0.70 → 0.42 s for the longest taunt);
  in the Z80 version they are sent in the background.
- One taunt ("Why don't you make it easy on yourself.") was missing its
  closing quote, so its `:RETURN` was part of the string and the next taunt
  was spoken instead. Fixed, and "you CPC" became "your CPC".

The speech handshake is unchanged (`&DF`, the text one character at a time
when the port reads 32, then CR), but MAME has no LambdaSpeak, so the
speech was only checked with a simulated one that logs what it receives.

### Not changed

- The head is drawn in pen 3 over the grid. Where a head line crosses a
  trace dot it erases it, `TEST` no longer sees a trace there, and a driver
  can slip through. Mode 1 has four pens and no write mode that keeps
  what is underneath, so this stays.
- `obs=obs+0.5` on an integer variable grows obstacles by 1, not 0.5; the
  game was balanced with that, so it stays.
- Obstacles can appear right in front of a driver.

## Repository

| | |
|---|---|
| `original/THE_WRATH_OF_THE_MCPC/` | the 2021 release: DSK and CDT images (contest version in `old/`), manual, screenshots, video, GPL source listing |
| `original/basic/` | the 2021 `WRATHJOY.BAS` and `WRATH-LS.BAS` from the disc, and their listings |
| `src/` | the 2026 BASIC listings (`fixonly/`: the bug fix alone) |
| `asm/` | the Z80 game (`wrath.asm`), generated tables (`data.asm`), CPC-computed head (`head-cpc.txt`) |
| `dsk/wrath.dsk` | the disc with all six programs |
| `tools/` | build, emulator test bot, profiler, analysis scripts |
| `docs/` | screenshots |

`src/` is generated: `tools/patch.py` applies every change to the 2021
listings in `original/basic/`, each edit checked against the line it
replaces, in three stages (fixes, speed-ups, Z80 loaders), and checks that
every `GOTO`/`GOSUB`/`RESTORE` target exists.

### Building and testing

You need MAME (tested with 0.264) with the `cpc464`, `cpc6128` and
`cpc_ddi1` romsets, [rasm](https://github.com/EdouardBERGE/rasm),
[iDSK](https://github.com/cpcsdk/idsk), `xvfb-run`, and Python 3 with
Pillow. Set their locations in `tools/local.sh` (see `tools/config.sh`).

    python3 tools/patch.py     # original/basic/*.txt -> src/
    tools/build.sh             # tables, assemble, tokenise on an emulated CPC 464,
                               # list back and compare, make dsk/wrath.dsk
    tools/run.sh dsk/wrath.dsk WRATHZ80 out 30000
                               # the bot plays 10 minutes; out/speed.txt has steps/s
                               # and stalls; isolated trace dots are counted
    tools/profile.sh dsk/wrath.dsk WRATHJOY build/WRATHJOY.BAS prof.txt
                               # time per BASIC line during games

`tools/wrath.lua` has more test options (speed level, a bot that steers
by the Z80 game's map, a simulated LambdaSpeak, sound logging); they are
described at its top.

## License

GPL-3.0-or-later, see [LICENSE](LICENSE). © 1985-2021 LambdaMikel; the 2026
changes are under the same license.
