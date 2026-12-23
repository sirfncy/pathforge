#!/bin/sh
# Three players through 60 waves, in pieces side by side (tests/balance.gd): how far each wave's
# best monster gets in %, L = so many got through, and where the ten lives are gone.
# Options go on to it:  sh tests/balance.sh --tougher=1.2     PLAYERS="typical" for one of them
cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-$HOME/Downloads/Godot.app/Contents/MacOS/Godot}"
PARTS="1-12 13-20 21-26 27-32 33-38 39-44 45-50 51-55 56-60"
OUT=$(mktemp -d)
for player in ${PLAYERS:-casual typical good}; do
	for waves in $PARTS; do echo "$player $waves"; done
done | xargs -P "$(sysctl -n hw.perflevel0.physicalcpu 2>/dev/null || nproc)" -L 1 sh -c \
	'"$0" --headless --path . --script res://tests/balance.gd -- --player="$3" --waves="$4" $2 2>/dev/null | tail -1 > "$1/$3.$4"' \
	"$GODOT" "$OUT" "$*"
for player in ${PLAYERS:-casual typical good}; do
	echo "$player"
	for waves in $PARTS; do cat "$OUT/$player.$waves"; done | tr '\n' ' ' | awk '{
		lives = 10
		for (i = 1; i <= NF; i++) {
			if (i % 10 == 1) printf("  %2d-%2d ", i, i + 9)
			printf(" %3s%s", $i, (i % 10 == 0) ? "\n" : "")
			if (lives > 0 && substr($i, 1, 1) == "L") { lives -= substr($i, 2) * ((i % 10 == 0) ? 5 : 1); if (lives <= 0) end = i }
		}
		print (end ? "  loses at wave " end : "  still holds")
	}'
done
rm -r "$OUT"
