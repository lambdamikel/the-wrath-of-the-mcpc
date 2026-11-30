#!/bin/bash
# build.sh -- assemble the machine-code game, tokenise the BASIC listings with a
# real CPC 464 (MAME), and make wrath.dsk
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
build() {  # listing NAME.BAS
  tools/tok.sh "$1" "$2" "build/$2" | grep -v -E '^(DSK|---|Amsdos)'
  python3 -I tools/debas.py "build/$2" | iconv -f latin1 -t utf-8 | sed 's/[[:space:]]*$//' > "build/$2.check"
  if diff -q <(sed 's/[[:space:]]*$//' "$1") "build/$2.check" >/dev/null; then echo "  $2: listing round-trips"
  else echo "  $2: LISTING DIFFERS"; diff <(sed 's/[[:space:]]*$//' "$1") "build/$2.check" | head; exit 1; fi
  rm "build/$2.check"
}
build src/WRATHJOY.txt WRATHJOY.BAS
build src/WRATH-LS.txt WRATH-LS.BAS
build src/fixonly/WRATHJOY.txt JOYFIX.BAS
build src/fixonly/WRATH-LS.txt LSFIX.BAS
build src/WRATHZ80.txt WRATHZ80.BAS
build src/WRATHZLS.txt WRATHZLS.BAS
rm -f build/wrath.dsk
( cd build && "$IDSK" wrath.dsk -n >/dev/null && for f in WRATHJOY.BAS WRATH-LS.BAS JOYFIX.BAS LSFIX.BAS WRATHZ80.BAS WRATHZLS.BAS WRATHZ80.BIN; do "$IDSK" wrath.dsk -i $f >/dev/null; done && "$IDSK" wrath.dsk -l | grep -i -E 'bas|bin' )
mkdir -p dsk && cp build/wrath.dsk dsk/wrath.dsk
