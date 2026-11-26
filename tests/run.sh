#!/bin/sh
# Run all simulation tests. Fails on test failures OR on script errors from Godot.
GODOT="${GODOT:-/Users/emilseres/Downloads/Godot.app/Contents/MacOS/Godot}"
cd "$(dirname "$0")/.." || exit 1
OUT=$("$GODOT" --headless --path . --script res://tests/run_tests.gd 2>&1)
STATUS=$?
echo "$OUT" | grep -v "^Godot Engine"
if echo "$OUT" | grep -q "SCRIPT ERROR"; then
	echo "FAILED: Godot reported script errors"
	exit 1
fi
exit $STATUS
