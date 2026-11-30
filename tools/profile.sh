#!/bin/bash
# profile.sh disk.dsk PROG file.BAS out.txt [frames] [seed] [ls]
set -e
H=$(dirname "$(realpath "$0")")
. "$H/config.sh"
P_PROG=$2 P_BAS=$(realpath "$3") P_OUT=$(realpath -m "$4") P_FRAMES=${5:-30000} P_SEED=${6:-7} P_LS=${7:-0} \
  mame_headless cpc464 -exp ddi1 -flop "$(realpath "$1")" -autoboot_script "$H/profile.lua" >/dev/null 2>&1 || true
head -1 "$4"
