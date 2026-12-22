#!/bin/zsh
# Builds the versions to share: build/Mazebelt-mac.zip and build/Mazebelt-windows.zip.
# Needs Godot's export templates (Godot: Editor > Manage Export Templates).
set -e
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/Downloads/Godot.app/Contents/MacOS/Godot}"
mkdir -p build/windows
touch build/.gdignore
rm -f build/Mazebelt-mac.zip build/Mazebelt-windows.zip build/windows/Mazebelt.exe
"$GODOT" --headless --path . --import > build/log.txt 2>&1
"$GODOT" --headless --path . --export-release macOS >> build/log.txt 2>&1
"$GODOT" --headless --path . --export-release Windows >> build/log.txt 2>&1
for f in build/Mazebelt-mac.zip build/windows/Mazebelt.exe; do
	[ -s "$f" ] || { echo "FAILED: $f was not built, see build/log.txt"; exit 1; }
done
cp tools/README-players.txt build/README.txt
(cd build && zip -qj Mazebelt-mac.zip README.txt && zip -qj Mazebelt-windows.zip windows/Mazebelt.exe README.txt)
ls -lh build/*.zip
