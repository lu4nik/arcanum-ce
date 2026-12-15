#!/bin/sh
# Install a build as the player's game (macOS).
#
#   scripts/mac_install.sh [BUILD_APP]
#
# BUILD_APP defaults to this checkout's out/build/macos/Release build. Refuses
# while the game runs. Replaces the bundle with rm -rf + cp -R (copying over
# the old bundle merges them and the signature check SIGKILLs the game), then
# checks the signature.
#
# Which branch the player plays is in CLAUDE.md: installing a main build over
# a lit25d one takes the 2.5D lighting and the weather away.

set -eu

GAME_DIR="/Applications/Arcanum"
DEST="$GAME_DIR/Arcanum Community Edition.app"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${1:-$REPO/out/build/macos/Release/Arcanum Community Edition.app}"

if pgrep -x arcanum-ce >/dev/null; then
    echo "mac_install: the game is running; close it first" >&2
    exit 1
fi
if [ ! -d "$SRC" ]; then
    echo "mac_install: no build at $SRC" >&2
    exit 1
fi

branch="$(git -C "$REPO" rev-parse --abbrev-ref HEAD 2>/dev/null || echo '?')"
commit="$(git -C "$REPO" rev-parse --short HEAD 2>/dev/null || echo '?')"
if grep -q "Lit25d" "$SRC/Contents/MacOS/arcanum-ce"; then
    kind="with 2.5D lighting"
else
    kind="WITHOUT 2.5D lighting"
fi

rm -rf "$DEST"
cp -R "$SRC" "$DEST"
codesign --verify --deep "$DEST"
echo "mac_install: installed $branch@$commit ($kind), signature OK"
