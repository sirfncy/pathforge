#!/bin/zsh
# Takes the title picture and the web page's pictures anew (tools/pictures.gd): hidden and silent.
cd "$(dirname "$0")/.."
LOG=$(mktemp)
open -g -j -W -n -a "${GODOT_APP:-$HOME/Downloads/Godot.app}" --args --audio-driver Dummy --path "$PWD" --log-file "$LOG" \
	--quit-after 6000 --resolution 2560x1440 --script tools/pictures.gd -- --maze --shots --quality=high
grep -A2 "ERROR" "$LOG"
grep "^[a-z]* [A-Z][A-Za-z]*$" "$LOG"
