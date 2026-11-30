# The Wrath of the MCPC

*Defeat the Quantum AI of the MCPC to regain control over your CPC!*

A game for the Amstrad / Schneider CPC by **LambdaMikel** (Michael Wessel),
written in 2021 in pure Locomotive BASIC 1.0 for the
[#CPCRetroDev 2021](https://itch.io/jam/cpcretrodev2021) contest, where it
**won the special prize for the Best AI**. In 2026 it got a bug fix, a
twice as fast BASIC version and a Z80 machine-code version with four
grid challenge levels.

<p>
<img src="docs/title.png" width="49%" alt="Title screen">
<img src="docs/level4.png" width="49%" alt="A game at challenge level 4 in the Z80 version, the MCPC's head complete">
</p>

## Downloads

| file | what |
|---|---|
| **[wrath-2026.dsk](https://github.com/lambdamikel/the-wrath-of-the-mcpc/releases/download/2026/wrath-2026.dsk)** | the 2026 versions: Z80, fast BASIC and fix-only, see [below](#what-is-on-the-2026-disc) |
| **[wrath-2021.dsk](https://github.com/lambdamikel/the-wrath-of-the-mcpc/releases/download/2026/wrath-2021.dsk)** | the three 2021 originals on one disc: `WRATH` (the #CPCRetroDev entry), `WRATHJOY` (joystick), `WRATH-LS` (LambdaSpeak) |
| [2021 release](https://github.com/lambdamikel/the-wrath-of-the-mcpc/releases/tag/2021) | the 2021 files as they were released, discs and tapes |

All versions together need 236 KB, more than the 178 KB of a CPC disc, so
they come on two discs. Put one in drive A of a CPC 464 with disc drive, a
664 or a 6128 (or any CPC emulator, or a Gotek) and type `RUN"DISC` for a
menu, or `RUN"WRATHZ80` to start the Z80 version straight away. The
manual and the 2021 files are also on the
[itch.io page](https://lambdamikel.itch.io/the-wrath-of-the-mcpc); everything
as released in 2021 is in [`original/`](original/).

<p>
<img src="docs/menu-2026.png" width="49%" alt="The menu of the 2026 disc">
<img src="docs/menu-2021.png" width="49%" alt="The menu of the 2021 disc">
</p>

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

## What is on the 2026 disc

`RUN"DISC` for the menu, or `RUN"` one of these:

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
`wrath-2021.dsk` holds the 2021 `WRATH.BAS`, `WRATHJOY.BAS` and
`WRATH-LS.BAS` unchanged, with their trace glitch; the 2021 `WRATH-LS`
still needs a LambdaSpeak (or a key press at every speech pause).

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

### 1. What was fixed: the trace glitch

Now and then a point was missing from a trace, and a dot appeared
somewhere else instead, in the bottom left corner of the screen. Here it
is in the 2021 game, running in MAME:

![The 2021 game: a trace point of the MCPC lands in the corner, and its trace has a hole](docs/glitch.png)

**How it was found.** The bot played the 2021 version for 10 minutes and
a script looked at every screenshot for trace dots with no neighbour. They
turned up as single dots near the bottom left corner, plotted at
coordinates like (43,102), (44,98), (21,116) and (19,84). Those are not
random: they are points of the MCPC head's DATA lines, unscaled, for example
`44,98` in `DATA origin,,0,100,6,100,12,100,22,103,36,101,44,98`. Only the head timer reads those numbers, so the dots were
trace points plotted with the head timer's coordinates. For every stray
dot there was a hole in a trace on the same screen, where the point
should have been.

**What was wrong: a race condition.** Locomotive BASIC runs
`EVERY`/`AFTER` event handlers **between any two statements** of the main
program, and all variables are global. The head of the MCPC is drawn by a
timer handler (`EVERY 20,3 GOSUB 1680`) that used `x` and `y` as scratch
variables: `x=VAL(x$):y=VAL(y$)`. The main loop used the same names to
pass the position of a trace point to its plot routine:

```
800 x=x1:y=y1:c=1:GOSUB 1120      ' set the point to plot ...
1150 DI:PLOT x,y,c                ' ... and DI only three statements later
```

When the timer fired between line 800 and the `DI`, `PLOT` drew the trace
point at the raw head coordinates (the handler scales and mirrors them
only afterwards), the real point went missing, and the AI's map marked the
wrong cell. It happened rarely because a `RETURN` without `EI` kept
interrupts off most of the time; the race was only open for a few
statements after each `EI`. In simple terms: two parts of the program
shared one notepad. The main loop wrote an address on it and turned away
for a moment, the timer wrote its own address over it, and the main loop
delivered to the wrong address.

The same sharing caused three less visible bugs. The second timer
(colours, eyes, obstacles) placed obstacles itself through the same plot
routine, which overwrote `x`, `y`, `c` and, for horizontal obstacles, the
AI's look-ahead distances `dl`, `dr`, `du`, `dd`. An `EI` inside that
routine let the head timer change `x`/`y` between two obstacle cells, so an
obstacle could end up in the wrong map cell and the AI wouldn't see it.
And the head timer's `t=REMAIN(3)` could hit the main loop's crash test
`t=TEST(..):IF t=1 OR t=2`.

**The fix.** The head handler uses its own variables (`hx`, `hy`, `hd`),
and the timer only *requests* an obstacle (`ob=1`), which the main loop
then places between two steps. Obstacles are entered into the map with
their own values, so the AI's look-ahead stays its own. With no handler
touching the main loop's variables any more, the `DI`/`EI` in the plot
routine are gone too. Measured with the bot, about 6.5 minutes of play per
run:

| | games | stray dots at head coordinates |
|---|---|---|
| `WRATHJOY` 2021 | 51 | 22 |
| `WRATHJOY` fixed | 48 | **0** |
| `WRATH-LS` 2021 | 50 | 5 |
| `WRATH-LS` fixed | 45 | **0** |

(The music `EVERY` was not involved: it only plays in the intro and on the
game-over screen. In the game there is the drone of the cell sounds and
the effects.)

### 2. How the BASIC became twice as fast

**Measure first.** A profiler (`tools/profile.sh`) watches every byte the
BASIC interpreter reads from the program text, knows from that which line
is running, and charges the emulated time to it. Each statement costs
about 0.5-3 ms on a CPC; comment lines inside the loop cost about 3 ms per
pass, and a trailing `REM` on an `IF` line costs time whenever the `IF` is
false. About 40% of every game step went into the routine that plots a
trace point and updates the AI's look-ahead maps:

<picture>
<source media="(prefers-color-scheme: dark)" srcset="docs/profile-dark.svg">
<img src="docs/profile-light.svg" alt="Milliseconds per game step by part of the program, 2021 code against the 2026 BASIC" width="100%">
</picture>

Milliseconds per game step, from the profiler: the 2021 code (`JOYFIX`,
with only the bug fix) against the 2026 BASIC (`WRATHJOY`), same bot, same
seed. The profiler counts everything from the start of the main loop to
the crash, teleports and obstacles included, so its totals are a little
higher than the steps per second measured between steps.

| part of the program | 2021 code | 2026 BASIC |
|---|---|---|
| plot and map update | 122 ms | 69 ms |
| move and crash test | 36 ms | 19 ms |
| head timer and its DATA | 31 ms | 15 ms |
| AI random turn | 28 ms | 6 ms |
| keys | 28 ms | 13 ms |
| eyes and colour timer | 24 ms | 11 ms |
| AI steering | 11 ms | 9 ms |
| obstacles | 6 ms | 5 ms |
| **whole step** | **294 ms** | **152 ms** |

**Then do less per step.** The rules of the game stay exactly the same:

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

`WRATHJOY` went from 3.61 to **7.64** steps per second, `WRATH-LS` from
3.40 to **7.10**, and the free memory during a game from 1214 to 2419
bytes. Everything moves twice as fast, so the game is harder; `JOYFIX` and
`LSFIX` keep the 2021 pace.

### 3. How the Z80 version was made

<picture>
<source media="(prefers-color-scheme: dark)" srcset="docs/speed-dark.svg">
<img src="docs/speed-light.svg" alt="Game steps per second: 2021 BASIC 3.61, fixed 3.86, fast BASIC 7.64, Z80 levels 8.35, 12.52, 16.72, 25.06" width="100%">
</picture>

**1. Split the work.** BASIC keeps what it does well and what has no
speed problem: the intro, the story, the laser title, the music, the end
screens and the LambdaSpeak setup. The game itself (the old BASIC lines
380-1250, both timer handlers, the teleport laser and the obstacles)
became [`asm/wrath.asm`](asm/wrath.asm), about 4.4 KB at `&7800`, with its
maps (5 x 1000 bytes) at `&9000`. BASIC loads it with
`MEMORY &77FF:LOAD"WRATHZ80.BIN",&7800`, starts a game with `CALL &7800`,
and reads the result from `&7803` (1: the MCPC crashed, 2: you crashed,
0: ESC).

**2. Replace `EVERY` by one clocked loop.** The machine code has no
interrupt handlers of its own. One loop wakes on every 300 Hz firmware
tick (`HALT`), reads the firmware clock and does what is due, in a fixed
order: a head segment every 20 frames (was `EVERY 20,3`), colours, eyes
and the 5% obstacle chance every 30 frames (was `EVERY 30,2`), an obstacle
cell every 3 frames, a game step every 6, 4, 3 or 2 frames. Nothing can
interrupt anything halfway, so the race of section 1 cannot happen.

**3. Translate the BASIC, line by line.** The BASIC program is the
specification: the same rules and AI (look-ahead maps, 5% random turns,
emergency teleports), step sizes, dotted traces, teleports with the XOR
laser, growing obstacles, and the same firmware calls for drawing, text
and sound, so even BASIC's `ENV`/`ENT` envelopes stay in force. Keys come
from `KM READ CHAR`, which is what `INKEY$` reads: same key buffer, same
joystick characters. RND is a 16-bit xorshift; every `ROUND(RND(1)*n)`
keeps its distribution.

**4. Let the CPC compute the head.** The head's coordinates go through
BASIC's floating point (`*2.9`, rounding to integers). Rather than
re-implementing that, `tools/headx.sh` runs the head timer's arithmetic
on the emulated CPC and prints every segment; `tools/gen.py` turns that
into an assembler table. Checked: all 3424 head pixels the machine code had
drawn after 116 of 156 segments lie exactly on the head the BASIC game
draws.

**5. Add the challenge levels.** `&7804` holds the level, so it survives
BASIC's `CLEAR` when you play again. The story now ends with a choice,
and so does the game-over screen:

<p>
<img src="docs/story.png" width="49%" alt="End of the story: Select grid challenge level (1-4)">
<img src="docs/gameover.png" width="49%" alt="Game over: Or 1-4: once more at that level">
</p>

The four levels are 8.3, 12.5, 16.7 and 25 steps per second; level 1 is
about the speed of the fast BASIC version.

**6. Test it like the BASIC.** The same bot plays it, plus a second bot
that reads the player's position and the game's own map from the
emulated RAM and steers away from traces, so games last long enough to
finish the head and grow the obstacles. Measured: 8.35, 12.52, 16.72 and
25.06 steps per second, at most 0.07-0.15 s between two steps (only the
teleport laser pauses the game, as it always did), no stray dot in 13
minutes of long games, the intro and game-over music playing as in 2021
(logged from the firmware's sound queue), and both versions running on a
464 and a 6128.

![A long game in the Z80 version](docs/game.png)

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
| `original/basic/` | the 2021 `WRATH.BAS` (contest), `WRATHJOY.BAS` and `WRATH-LS.BAS` from the discs, and their listings |
| `src/` | the 2026 BASIC listings (`fixonly/`: the bug fix alone), the two disc menus |
| `asm/` | the Z80 game (`wrath.asm`), generated tables (`data.asm`), CPC-computed head (`head-cpc.txt`) |
| `dsk/` | `wrath-2026.dsk` and `wrath-2021.dsk` |
| `tools/` | build, emulator test bot, profiler, analysis scripts |
| `docs/` | screenshots, charts, and the two profiles the chart is made from |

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
                               # list back and compare, make dsk/wrath-2026.dsk and
                               # dsk/wrath-2021.dsk
    tools/run.sh dsk/wrath-2026.dsk WRATHZ80 out 30000
                               # the bot plays 10 minutes; out/speed.txt has steps/s
                               # and stalls; isolated trace dots are counted
    tools/profile.sh dsk/wrath-2026.dsk WRATHJOY build/WRATHJOY.BAS prof.txt
                               # time per BASIC line during games
    python3 tools/charts.py docs/profile-2021.txt docs/profile-2026.txt
                               # the README charts (SVG, light and dark)

`tools/menutest.lua` checks that each menu entry loads the right program.
`tools/wrath.lua` has more test options (speed level, a bot that steers
by the Z80 game's map, a simulated LambdaSpeak, sound logging); they are
described at its top.

## License

GPL-3.0-or-later, see [LICENSE](LICENSE). © 1985-2021 LambdaMikel; the 2026
changes are under the same license.
