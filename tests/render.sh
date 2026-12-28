#!/usr/bin/env bash
# Builds docs/images/*.png from tests/preview.c with headless Edge or Chrome.
# Usage: tests/render.sh [path to a rounded .ttf for the title]
# Set CC or BROWSER to override the compiler or browser.
set -euo pipefail
cd "$(dirname "$0")/.."
out=tests/out
mkdir -p "$out" docs/images
if [ -z "${SKIP_BUILD:-}" ]; then
    ${CC:-cc} -Wall -Wextra tests/preview.c -lm -o "$out/preview"
    "$out/preview" "$out"
fi
if [ -n "${1:-}" ]; then
    { printf '@font-face{font-family:Rounded;src:url(data:font/ttf;base64,'; base64 "$1" | tr -d '\n'; printf ')}'; } > "$out/font.css"
    for page in banner modes; do
        awk -v css="$out/font.css" 'NR==1 { getline font < css; i = index($0, "/*FONT*/"); $0 = substr($0, 1, i - 1) font substr($0, i + 8) } { print }' "$out/$page.html" > "$out/$page.tmp"
        mv "$out/$page.tmp" "$out/$page.html"
    done
fi
browser="${BROWSER:-}"
for candidate in google-chrome chromium microsoft-edge "/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"; do
    [ -n "$browser" ] || browser="$(command -v "$candidate" || true)"
done
[ -n "$browser" ] || { echo "error: no Chrome or Edge found; set BROWSER" >&2; exit 1; }
root="$(pwd -W 2>/dev/null || pwd)"
shot() {
    "$browser" --headless=new --disable-gpu --hide-scrollbars --no-first-run --user-data-dir="$root/$out/profile-$1" \
        --window-size="$2" --screenshot="$root/docs/images/$1.png" "file:///${root#/}/$out/$1.html" >/dev/null 2>&1
}
shot banner 1600,760 &
shot modes 1600,1000 &
wait
ls -l docs/images
