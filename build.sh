#!/usr/bin/env bash
# Builds in the Linux filesystem so package permissions are right under WSL.
set -euo pipefail
export THEOS="${THEOS:-$HOME/theos}"
src="$(cd "$(dirname "$0")" && pwd)"
work="$HOME/.cache/liquidbars27-build"
mkdir -p "$work"
find "$work" -mindepth 1 -maxdepth 1 ! -name .theos -exec rm -rf {} +
tar -C "$src" --exclude=./tests/out --exclude=./packages --exclude=./.theos -cf - . | tar -C "$work" --no-same-permissions -xf -
find "$work" -path "$work/.theos" -prune -o -type d -exec chmod 755 {} + -o -type f -exec chmod 644 {} +
make -C "$work" clean package FINALPACKAGE=1 "$@"

# iOS 18 needs an arm64 slice for App Store apps and an arm64e slice with the
# versioned ABI bit (cpusubtype 0x80000002) for system apps.
lipo="$THEOS/toolchain/linux/iphone/bin/lipo"
stage="$work/.theos/_/var/jb/Library"
for bin in "$stage/MobileSubstrate/DynamicLibraries/LiquidBars27.dylib" \
           "$stage/PreferenceBundles/LiquidBars27Prefs.bundle/LiquidBars27Prefs"; do
    slice="$(mktemp)"
    "$lipo" "$bin" -thin arm64 -output "$slice"
    "$lipo" "$bin" -thin arm64e -output "$slice"
    header="$(od -An -tx1 -N12 "$slice" | tr -d ' \n')"
    rm -f "$slice"
    if [ "$header" != "cffaedfe0c00000102000080" ]; then
        echo "error: $bin has an outdated arm64e ABI ($header)" >&2
        exit 1
    fi
    echo "verified $(basename "$bin"): arm64 + arm64e (iOS 14+ ABI)"
done

mkdir -p "$src/packages"
cp "$work"/packages/*.deb "$src/packages/"
