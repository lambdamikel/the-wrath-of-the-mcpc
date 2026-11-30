#!/bin/bash
# tok.sh listing.txt NAME.BAS out.bas -- tokenise an ASCII listing with a real
# CPC 464 BASIC 1.0 (in MAME) and write an AMSDOS file with header
set -e
H=$(dirname "$(realpath "$0")")
. "$H/config.sh"
SRC=$(realpath "$1"); NAME=$2; OUT=$(realpath -m "$3")
W=$(mktemp -d)
iconv -f utf-8 -t latin1 "$SRC" | sed "s/$/\r/" > "$W/SRC.TXT"
( cd "$W" && "$IDSK" t.dsk -n >/dev/null && "$IDSK" t.dsk -i SRC.TXT -t 0 >/dev/null )
T_SRC=SRC.TXT T_OUT="$W/prog.bin" T_LOG="$W/log.txt" \
  mame_headless cpc464 -exp ddi1 -flop "$W/t.dsk" -autoboot_script "$H/tok.lua" >/dev/null 2>&1 || true
tr -d '\r' < "$W/log.txt" | grep -v '^$' | tail -3 | sed 's/^/  cpc> /'
python3 -I "$H/amsdos.py" "$W/prog.bin" "$NAME" "$OUT"
rm -rf "$W"
