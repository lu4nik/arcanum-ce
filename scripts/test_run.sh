#!/bin/sh
# Scripted test run of the game (macOS).
#
#   scripts/test_run.sh [-s SAVE] [-t TIMEOUT] [-i] [-m] SCRIPT
#
# SCRIPT is a gamepad script (commands in first_party/tig/src/gamepad_script.c:
# wait/press/hold/release/axis/key/mouse/shot/state/quit). Use absolute paths
# in `shot`.
#
#   -s SAVE     load this save straight from the main menu: the .gsi name
#               without the extension, e.g. "Slot0068кролик"
#   -t TIMEOUT  seconds before the run is killed (default 60)
#   -i          run the player's installed build instead of a test copy
#   -m          keep the logos and the intro movie (they are skipped otherwise)
#
# By default this repo's build (out/build/macos/Release) is copied next to the
# player's one as "Arcanum CE test.app", so the build the player plays stays
# as it is. The game finds its data from the folder the .app sits in, so the
# copy has to live in /Applications/Arcanum too.
#
# Refuses to start while any copy of the game runs: a test load rewrites
# Save/Current, which the running game uses. Kills only its own process at the
# end (the game ignores SIGTERM, and `quit` only opens the exit dialog).
#
# OFFSCREEN=1 runs headless (dummy video, software render, no sound; 800x600,
# so screen coordinates differ from the windowed 1152x720).

set -u

GAME_DIR="/Applications/Arcanum"
LOG="$HOME/Library/Logs/arcanum-ce.log"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_APP="$REPO/out/build/macos/Release/Arcanum Community Edition.app"
TEST_APP="$GAME_DIR/Arcanum CE test.app"
PLAYER_APP="$GAME_DIR/Arcanum Community Edition.app"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

SAVE=""
TIMEOUT=60
USE_INSTALLED=0
KEEP_MOVIES=0
while getopts "s:t:im" opt; do
    case "$opt" in
    s) SAVE="$OPTARG" ;;
    t) TIMEOUT="$OPTARG" ;;
    i) USE_INSTALLED=1 ;;
    m) KEEP_MOVIES=1 ;;
    *) sed -n '2,13p' "$0" >&2; exit 2 ;;
    esac
done
shift $((OPTIND - 1))
SCRIPT="${1:-}"
if [ -z "$SCRIPT" ] || [ ! -f "$SCRIPT" ]; then
    echo "test_run: no script file given" >&2
    exit 2
fi

if pgrep -x arcanum-ce >/dev/null; then
    echo "test_run: the game is running (the player may be playing); not starting" >&2
    exit 1
fi

if [ "$USE_INSTALLED" = 1 ]; then
    APP="$PLAYER_APP"
else
    if [ ! -d "$BUILD_APP" ]; then
        echo "test_run: no build at $BUILD_APP (cmake --build --preset macos-release)" >&2
        exit 1
    fi
    rm -rf "$TEST_APP"
    cp -R "$BUILD_APP" "$TEST_APP"
    APP="$TEST_APP"
fi
BIN="$APP/Contents/MacOS/arcanum-ce"

if [ -n "$SAVE" ] && [ ! -f "$GAME_DIR/modules/Arcanum/Save/$SAVE.gsi" ]; then
    echo "test_run: no save $SAVE.gsi in $GAME_DIR/modules/Arcanum/Save" >&2
    exit 1
fi

set --
[ "$KEEP_MOVIES" = 1 ] || set -- "$@" ARCANUM_FAST_START=1
[ -n "$SAVE" ] && set -- "$@" "ARCANUM_AUTOLOAD_SLOT=$SAVE"
set -- "$@" "ARCANUM_GAMEPAD_SCRIPT=$SCRIPT" SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS=1
if [ -n "${OFFSCREEN:-}" ]; then
    set -- "$@" SDL_VIDEO_DRIVER=dummy SDL_RENDER_DRIVER=software SDL_AUDIO_DRIVER=dummy
fi

caffeinate -dims -t "$TIMEOUT" &
# The game truncates its log on start anyway; doing it first keeps a `quit`
# line from the previous run from ending this one at once.
: > "$LOG"
env "$@" "$BIN" >/dev/null 2>&1 &
PID=$!
echo "test_run: pid $PID, $APP"

i=0
while [ "$i" -lt "$TIMEOUT" ] && kill -0 "$PID" 2>/dev/null; do
    sleep 1
    i=$((i + 1))
    if grep -q "Gamepad script: quit" "$LOG" 2>/dev/null; then
        break
    fi
    if [ $((i % 10)) -eq 0 ]; then
        echo "test_run: ${i}s rss=$(ps -o rss= -p "$PID" | tr -d ' ') KB"
    fi
done

if kill -0 "$PID" 2>/dev/null; then
    kill -9 "$PID"
    echo "test_run: stopped after ${i}s"
else
    echo "test_run: the game exited by itself after ${i}s (crash? see $LOG)"
fi

# Drop the test copy so it does not show up next to the player's game in
# Launchpad / Spotlight (macOS registers every .app it sees).
if [ "$USE_INSTALLED" != 1 ]; then
    sleep 1
    "$LSREGISTER" -u "$TEST_APP" >/dev/null 2>&1
    rm -rf "$TEST_APP"
fi
exit 0
