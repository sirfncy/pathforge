#!/bin/sh
# Run all simulation tests. Fails on test failures OR on script errors from Godot.
GODOT="${GODOT:-$HOME/Downloads/Godot.app/Contents/MacOS/Godot}"
cd "$(dirname "$0")/.." || exit 1
# (The limit counts from when the tests are over: with a script that does not compile Godot would wait for ever.)
OUT=$("$GODOT" --headless --path . --quit-after 10 --script res://tests/run_tests.gd 2>&1)
STATUS=$?
echo "$OUT" | grep -v "^Godot Engine"
if echo "$OUT" | grep -q "SCRIPT ERROR"; then
	echo "FAILED: Godot reported script errors"
	exit 1
fi
exit $STATUS
