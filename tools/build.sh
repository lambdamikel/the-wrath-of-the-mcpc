#!/bin/bash
# build.sh -- assemble the machine-code game, tokenise the BASIC listings with a
# real CPC 464 (MAME), and make dsk/wrath-2026.dsk and dsk/wrath-2021.dsk
#   src/WRATHJOY.txt, src/WRATH-LS.txt                 -> WRATHJOY.BAS, WRATH-LS.BAS (fixed + faster)
#   src/fixonly/WRATHJOY.txt, src/fixonly/WRATH-LS.txt -> JOYFIX.BAS, LSFIX.BAS (fixed, original speed)
#   src/WRATHZ80.txt, src/WRATHZLS.txt + asm/wrath.asm -> WRATHZ80.BAS, WRATHZLS.BAS, WRATHZ80.BIN
set -e
cd "$(dirname "$0")/.."
. tools/config.sh
python3 -I tools/gen.py
rm -f build/wrathz80.raw
( cd asm && "$RASM" wrath.asm -ob ../build/wrathz80.raw -s -os ../build/wrathz80.sym 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -E -i 'error|Write binary|\[wrath' || true )
[ -f build/wrathz80.raw ] || { echo "build: assembly failed" >&2; exit 1; }
python3 -I tools/amsdos.py build/wrathz80.raw WRATHZ80.BIN build/WRATHZ80.BIN 7800 7800
build() {  # listing NAME.BAS [out]: tokenise, list back, compare
  out=${3:-build/$2}
  mkdir -p "$(dirname "$out")"
  tools/tok.sh "$1" "$2" "$out" | grep -v -E '^(DSK|---|Amsdos)'
  python3 -I tools/debas.py "$out" | iconv -f latin1 -t utf-8 | sed 's/[[:space:]]*$//' > "$out.check"
  if diff -q <(sed 's/[[:space:]]*$//' "$1") "$out.check" >/dev/null; then echo "  $out: listing round-trips"
  else echo "  $out: LISTING DIFFERS"; diff <(sed 's/[[:space:]]*$//' "$1") "$out.check" | head; exit 1; fi
  rm "$out.check"
}
build src/WRATHJOY.txt WRATHJOY.BAS
build src/WRATH-LS.txt WRATH-LS.BAS
build src/fixonly/WRATHJOY.txt JOYFIX.BAS
build src/fixonly/WRATH-LS.txt LSFIX.BAS
build src/WRATHZ80.txt WRATHZ80.BAS
build src/WRATHZLS.txt WRATHZLS.BAS
build src/DISC2026.txt DISC.BAS build/2026/DISC.BAS
build src/DISC2021.txt DISC.BAS build/2021/DISC.BAS
# dsk/wrath-2026.dsk: the menu, the six 2026 programs and the machine code
mkdir -p dsk
rm -f build/wrath-2026.dsk build/wrath-2021.dsk
( cd build && "$IDSK" wrath-2026.dsk -n >/dev/null && "$IDSK" wrath-2026.dsk -i 2026/DISC.BAS >/dev/null &&
  for f in WRATHZ80.BAS WRATHZLS.BAS WRATHJOY.BAS WRATH-LS.BAS JOYFIX.BAS LSFIX.BAS WRATHZ80.BIN; do "$IDSK" wrath-2026.dsk -i $f >/dev/null; done )
# dsk/wrath-2021.dsk: the menu and the three 2021 originals, unchanged
( cd build && "$IDSK" wrath-2021.dsk -n >/dev/null && "$IDSK" wrath-2021.dsk -i 2021/DISC.BAS >/dev/null &&
  for f in WRATH.BAS WRATHJOY.BAS WRATH-LS.BAS; do "$IDSK" wrath-2021.dsk -i ../original/basic/$f >/dev/null; done )
for d in 2026 2021; do
  echo "  wrath-$d.dsk:"; "$IDSK" build/wrath-$d.dsk -l | grep -i -E 'bas|bin' | sed 's/^/    /'
  cp build/wrath-$d.dsk dsk/wrath-$d.dsk
done
