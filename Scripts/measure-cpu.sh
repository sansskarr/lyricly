#!/bin/zsh
# Measures the app's CPU use per style on the demo song, window on screen.
# Usage: cpu-bench.sh <label> <build:yes|no> [style ...]
# Flags must stay in key/value pairs with --demo last: a stray word is taken by AppKit as a file to open,
# and an app opened "with a file" never shows its main window.
root="$(cd "$(dirname "$0")/.." && pwd)"
label="$1"; build="$2"; shift 2
styles=("$@"); [[ ${#styles} -eq 0 ]] && styles=(ship fisheye mercury visual neon flap karaoke stage paper sleeve)
app="$root/.build/bench/Lyricly.app"
if [[ "$build" == yes ]]; then
  swift build --package-path "$root" -c release 2>&1 | grep -E "error|Build complete" | sort -u
  mkdir -p "$root/.build/bench"
  rsync -a --delete "$root/dist/Lyricly.app/" "$app/"
  cp "$(swift build --package-path "$root" -c release --show-bin-path)/Lyricly" "$app/Contents/MacOS/Lyricly"
  codesign --force --sign - "$app" >/dev/null 2>&1
fi
nap() { perl -e "select(undef,undef,undef,$1)"; }
running() { pgrep -f ".build/bench/Lyricly.app/Contents/MacOS/Lyricly" | head -1; }
quit() { osascript -e "tell application \"$app\" to quit" >/dev/null 2>&1; for i in {1..20}; do [[ -z "$(running)" ]] && break; nap 0.5; done; }
secs() { ps -o cputime= -p $1 | awk -F'[:.]' '{ if (NF==3) print $1*60+$2+$3/100; else print $1*3600+$2*60+$3+$4/100 }'; }
[[ -x "$root/.build/windows-probe" ]] || swiftc -O -o "$root/.build/windows-probe" "$root/Scripts/WindowProbe.swift"
# Nothing is drawn while the display sleeps or the Mac is locked; numbers taken then mean nothing.
quit
for style in $styles; do
  for section in ${=SECTIONS:-styles}; do
    open -n "$app" --args --style $style --section $section --demo
    nap 5
    pid=$(running)
    [[ -z "$pid" ]] && { echo "$label\t$style\t$section\tdid not start"; continue; }
    shown=$("$root/.build/windows-probe" | grep -c "onscreen 1 layer 0 size 1[0-9][0-9][0-9]")
    a=$(secs $pid); nap 10; b=$(secs $pid)
    printf "%s\t%s\t%s\t%.0f%%\t%s\n" "$label" "$style" "$section" $(( (b - a) * 10 )) "$([[ $shown -gt 0 ]] && echo on-screen || echo NOT-ON-SCREEN)"
    quit
  done
done
