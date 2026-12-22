#!/bin/zsh
# Makes the title picture and the web page's pictures anew, without a window or a sound:
# tools/poster.gd, tools/labyrinth.gd and tools/pictures.gd, in that order.
cd "$(dirname "$0")/.."
LOG=$(mktemp)
take() {
	python3 -I tools/unseen.py --path "$PWD" --log-file "$LOG" --quit-after 20000 --resolution 2560x1440 \
		--script "$1" -- --quality=high --shots ${=2} > /dev/null 2>&1
	grep -A2 "ERROR" "$LOG"
	grep "^[a-z_-]* [A-Z][A-Za-z]*$" "$LOG"
}
take tools/poster.gd --monster-gallery
take tools/labyrinth.gd --monster-gallery
take tools/pictures.gd
