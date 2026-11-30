#!/bin/bash
# headx.sh -- let a CPC 464 compute the head segments (asm/head-cpc.txt)
# It runs the head-timer arithmetic of the BASIC game (READ, *3, *2.9+2,
# integer rounding) on the head DATA of src/WRATHJOY.txt and prints every
# segment, so the machine code draws exactly what BASIC drew.
set -e
cd "$(dirname "$0")/.."
. tools/config.sh
W=$(mktemp -d)
{ printf '10 DEFINT a-v:DEFINT x-z\n20 RESTORE 2680:PRINT "BEGIN"\n'
  printf '30 READ hx,hy:IF hx=-2 THEN READ ox!,oy!:lx=ox!*3:ly=oy!*2.9+2:GOTO 30\n'
  printf '40 IF hx=-1 THEN PRINT "END":END\n50 x3=hx*3:y3=hy*2.9+2\n60 PRINT "S";lx;ly;x3;y3\n70 lx=x3:ly=y3:GOTO 30\n'
  awk '$1>=2680 && $1<=3120' src/WRATHJOY.txt; } | sed 's/$/\r/' > "$W/HEADX.TXT"
( cd "$W" && "$IDSK" t.dsk -n >/dev/null && "$IDSK" t.dsk -i HEADX.TXT -t 0 >/dev/null )
R_SRC=HEADX.TXT R_OUT="$W/out.txt" mame_headless cpc464 -exp ddi1 -flop "$W/t.dsk" -autoboot_script tools/runprint.lua >/dev/null 2>&1 || true
tr -d '\r' < "$W/out.txt" | grep '^S' > asm/head-cpc.txt
echo "headx: $(wc -l < asm/head-cpc.txt) segments"
rm -rf "$W"
