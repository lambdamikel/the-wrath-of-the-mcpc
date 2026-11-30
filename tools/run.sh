#!/bin/bash
# run.sh disk.dsk PROG outdir [frames] [seed] [ls]
#   Boot a CPC 464 + DDI-1 in MAME (headless), RUN"PROG, let the bot play,
#   snapshot every 25 frames into outdir, write outdir/speed.txt.
set -e
H=$(dirname "$(realpath "$0")")
. "$H/config.sh"
DSK=$(realpath "$1"); PROG=$2; OUT=$(realpath -m "$3"); FR=${4:-30000}; SEED=${5:-7}; LS=${6:-0}
rm -rf "$OUT"; mkdir -p "$OUT"
W_PROG=$PROG W_FRAMES=$FR W_SHOTS="$OUT" W_EVERY=25 W_SEED=$SEED W_LS=$LS \
  mame_headless cpc464 -exp ddi1 -flop "$DSK" -autoboot_script "$H/wrath.lua" >/dev/null 2>&1 || true
cat "$OUT/speed.txt"
python3 -I "$H/orphans.py" "$OUT" ${VERBOSE:+-v}
