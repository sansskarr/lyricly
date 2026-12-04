#!/bin/zsh
# Compares the packaged app (dist) with the current source for one or more styles, at 60 frames a second on
# the demo song, back to back, using macOS's own CPU meter. Usage: compare-builds.sh [style ...]
# The screen must be on and unlocked: nothing is drawn otherwise and every figure reads 2-4%.
root="$(cd "$(dirname "$0")/.." && pwd)"
styles=("$@"); [[ ${#styles} -eq 0 ]] && styles=(flap)
probe="$root/.build/display-probe"
[[ -x "$probe" ]] || { print 'import CoreGraphics\nprint(CGDisplayIsAsleep(CGMainDisplayID()) != 0 ? "asleep" : "awake")' > "$root/.build/display.swift"; swiftc -O -o "$probe" "$root/.build/display.swift"; }
if "$probe" | grep -q "asleep: true\|^asleep"; then echo "The display is asleep. Wake and unlock the Mac, then run this again."; exit 1; fi
old="$root/.build/bench-old/Lyricly.app"; new="$root/.build/bench/Lyricly.app"
mkdir -p "$root/.build/bench-old" "$root/.build/bench"
rsync -a --delete "$root/dist/Lyricly.app/" "$old/"; rsync -a --delete "$root/dist/Lyricly.app/" "$new/"
swift build --package-path "$root" -c release 2>&1 | grep -E "error|Build complete" | sort -u
cp "$(swift build --package-path "$root" -c release --show-bin-path)/Lyricly" "$new/Contents/MacOS/Lyricly"
codesign --force --sign - "$old" >/dev/null 2>&1; codesign --force --sign - "$new" >/dev/null 2>&1
nap() { perl -e "select(undef,undef,undef,$1)"; }
one() {  # app, match, log
  rm -f "$3"
  open -n "$1" --args --style $4 --section styles -frameRateOverride 60 --frame-log "$3" --demo
  nap 6
  local pid=$(pgrep -f "$2/Lyricly.app/Contents/MacOS/Lyricly" | head -1)
  local cpu=$(top -l 5 -s 3 -pid $pid -stats cpu 2>/dev/null | grep -E "^[0-9]+\.[0-9]+ *$" | tail -4 | awk '{c+=$1} END {printf "%.0f", c/NR}')
  local fps=$(tail -1 "$3" 2>/dev/null | tr -d '\n')
  osascript -e "tell application \"$1\" to quit" >/dev/null 2>&1
  for i in {1..20}; do pgrep -f "$2/Lyricly.app/Contents/MacOS/Lyricly" >/dev/null || break; nap 0.5; done
  echo "$cpu% (${fps:-no frames} fps)"
}
# Keep the display awake for the length of the run; this does not stop anyone locking the Mac by hand.
caffeinate -d -w $$ &
log="${TMPDIR:-/tmp}/lyricly-frames.txt"
echo "style\tpackaged app\tcurrent source"
for style in $styles; do
  for round in 1 2; do
    a=$(one "$old" ".build/bench-old" "$log" $style); b=$(one "$new" ".build/bench" "$log" $style)
    echo "$style\t$a\t$b"
  done
done
"$probe" | grep -q "asleep: true" && echo "The display went to sleep during the run; discard these figures."
