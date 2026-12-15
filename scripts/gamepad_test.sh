#!/bin/sh
# Old entry point: run the player's installed build with a gamepad script,
# logos and intro included. Prefer scripts/test_run.sh (test copy, fast start,
# autoload). Kills only its own game process now, not every running copy.
# Usage: scripts/gamepad_test.sh SCRIPT [TIMEOUT]
exec "$(dirname "$0")/test_run.sh" -i -m -t "${2:-60}" "$1"
