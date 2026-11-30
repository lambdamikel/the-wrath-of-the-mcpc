# Tool locations for the scripts in tools/. Override them in the environment
# or in tools/local.sh (not in git), e.g.
#   CPC_ROMS=$HOME/mame-roms     # MAME romsets: cpc464/, cpc6128/, cpc_ddi1/
#   IDSK=$HOME/bin/iDSK RASM=$HOME/bin/rasm
_cfgdir=$(dirname "${BASH_SOURCE[0]}")
[ -f "$_cfgdir/local.sh" ] && . "$_cfgdir/local.sh"
: "${CPC_ROMS:=$HOME/mame-roms}"
: "${MAME:=mame}"
: "${IDSK:=iDSK}"
: "${RASM:=rasm}"
export CPC_ROMS MAME IDSK RASM
# headless MAME: no window, no sound, as fast as possible
mame_headless() {
  env -u WAYLAND_DISPLAY GDK_BACKEND=x11 timeout 1500 xvfb-run -a \
    "$MAME" -rompath "$CPC_ROMS" -video none -sound none -nothrottle -skip_gameinfo "$@"
}
