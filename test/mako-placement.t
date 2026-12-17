#!/bin/sh
# test/mako-placement.t - stub-driven. The placement is AUTHORED per shape in
# shapes/<shape>/mako.conf; this asserts mako-placement reads the shape hwdp
# reports, resolves @middle to the geometrically middle output (median x) on
# a wall, uses a panel's fragment verbatim, and otherwise falls back to
# hush's default.conf: SAYING SO when a shape was named, quietly when none
# was. hwdp, wlr-randr and makoctl are stubbed; nothing on the box.
set -eu

. "$(dirname "$0")/harness_lib"
harness_init mako-placement

MP=$HERE/bin/mako-placement
mkdir -p "$T/bin" "$T/shapes/BL" "$T/shapes/EP+EP+EP" "$T/shapes/single"
printf '#!/bin/sh\nexit 0\n' > "$T/bin/makoctl"; chmod +x "$T/bin/makoctl"

# two authored fragments, named the way the resolver names desks: a panel
# and a three-output wall ('+' in a directory name is part of the contract)
printf 'anchor=top-right\n' > "$T/shapes/BL/mako.conf"
printf 'output=@middle\nanchor=bottom-center\n' \
  > "$T/shapes/EP+EP+EP/mako.conf"
# AND A RETIRED NAME, planted: the old chain fell back to shapes/single/ for
# any desk it could not place. Nothing may ever read this file now.
printf 'anchor=center\n' > "$T/shapes/single/mako.conf"

# hwdp shape -> echo $STUB_SHAPE; wlr-randr -> $STUB_N outputs, out
# of x-order so the median-by-position (not row order) is exercised.
cat > "$T/bin/hwdp" <<'EOF'
#!/bin/sh
[ "$1" = shape ] && { echo "${STUB_SHAPE:-}"; exit 0; }
# ui: emit MAKO_FONT (empty unless STUB_MAKO_FONT set), the lo-res
# signal mako-placement keys the density font+box append on.
[ "$1" = ui ] && { printf 'MAKO_FONT=%s\n' "${STUB_MAKO_FONT:-}"
                   exit 0; }
exit 0
EOF
cat > "$T/bin/wlr-randr" <<'EOF'
#!/bin/sh
one() { printf '%s "x"\n  Enabled: yes\n  Position: %s,0\n' "$1" "$2"; }
case "${STUB_N:-3}" in
  0) : ;;                                     # no outputs live
  1) one DP-1 0 ;;
  *) one DP-3 4320; one DP-1 0; one DP-2 2160 ;;
esac
EOF
chmod +x "$T/bin/hwdp" "$T/bin/wlr-randr"

run() {   # STUB_SHAPE / STUB_N / STUB_MAKO_FONT in env
  env -i PATH="$T/bin:/usr/bin:/bin" HOME="$T/home" \
    MAKO_SHAPES="$T/shapes" MAKO_ACTIVE="$T/out.active" \
    ${STUB_SHAPE:+STUB_SHAPE="$STUB_SHAPE"} ${STUB_N:+STUB_N="$STUB_N"} \
    ${STUB_MAKO_FONT:+STUB_MAKO_FONT="$STUB_MAKO_FONT"} \
    sh "$MP" 2>"$T/err"
}
A=$T/out.active

# --- a wall: @middle resolves to the middle output (DP-2 at x=2160) ----------
STUB_SHAPE=EP+EP+EP STUB_N=3 run
grep -q '^output=DP-2$' "$A" || { cat "$A"; fail "wall not centered on DP-2"; }
grep -q '^anchor=bottom-center$' "$A" || fail "wall not bottom-center"
grep -q '@middle' "$A" && fail "@middle placeholder left unresolved"

# --- a panel: verbatim top-right, no output pin -----------------------------
STUB_SHAPE=BL STUB_N=1 run
grep -q '^anchor=top-right$' "$A" || fail "panel not top-right"
grep -q '^output=' "$A" && fail "panel wrongly pinned an output"
[ ! -s "$T/err" ] || fail "an authored shape said something: $(cat "$T/err")"

# --- a desk nobody authored: hush's default, and SAID ------------------------
DEF=$HERE/share/mako/default.conf
STUB_SHAPE=EL+EP STUB_N=1 run
cmp -s "$A" "$DEF" || fail "an unauthored desk did not get hush's default:
$(cat "$A")"
grep -q "shape 'EL+EP'" "$T/err" \
  || fail "falling back for a named desk was not said: [$(cat "$T/err")]"

# --- no shape at all (no resolver answer): hush's default, QUIETLY -----------
run
cmp -s "$A" "$DEF" || fail "no shape did not get hush's default: $(cat "$A")"
[ ! -s "$T/err" ] || fail "hush standalone was noisy: $(cat "$T/err")"

# --- a broken install (no readable source) fails LOUD, writing nothing -------
cp "$A" "$T/before"
env -i PATH="$T/bin:/usr/bin:/bin" HOME="$T/home" MAKO_SHAPES="$T/shapes" \
  MAKO_ACTIVE="$A" MAKO_SRC="$T/no-such.conf" sh "$MP" 2>"$T/err" \
  && fail "an unreadable source exited 0"
grep -q 'cannot read' "$T/err" || fail "an unreadable source was not named"
cmp -s "$A" "$T/before" || fail "an unreadable source rewrote the placement"

# --- a wall but @middle unresolvable (no outputs) -> drop the output line -----
STUB_SHAPE=EP+EP+EP STUB_N=0 run
grep -q '^anchor=bottom-center$' "$A" || fail "unresolvable wall lost anchor"
grep -q '^output=' "$A" && fail "unresolvable @middle left a bad output line"

# --- density (lodpi): MAKO_FONT set -> font + a SHRUNK box appended LAST, so
# they override mako/config's own values (mako is last-wins). ------------------
STUB_SHAPE=BL STUB_N=1 STUB_MAKO_FONT='Inter 11' run
grep -q '^font=Inter 11$' "$A" || fail "lodpi: mako font not appended"
grep -q '^width=320$' "$A" || fail "lodpi: mako box width not appended"
grep -q '^max-icon-size=48$' "$A" || fail "lodpi: mako icon size not appended"

# --- hidpi: MAKO_FONT empty -> NO font/box lines (base config stands) ---------
STUB_SHAPE=BL STUB_N=1 run
grep -q '^font=' "$A" && fail "hidpi: mako font wrongly appended"
grep -q '^width=' "$A" && fail "hidpi: mako box wrongly appended"

pass
