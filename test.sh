#!/bin/sh
# Headless, and faster than real time. Exits non-zero if a check fails.
cd "$(dirname "$0")" || exit 1
godot --headless --path . --import >/dev/null 2>&1
exec godot --headless --path . --fixed-fps 60 res://tests/tests.tscn
