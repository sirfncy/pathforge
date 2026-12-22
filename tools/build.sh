#!/bin/zsh
# Builds the versions to share: build/Pathforge-mac.zip and build/Pathforge-windows.zip.
# Needs Godot's export templates (Godot: Editor > Manage Export Templates).
set -e
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/Downloads/Godot.app/Contents/MacOS/Godot}"
mkdir -p build/windows
touch build/.gdignore
rm -f build/Pathforge-mac.zip build/Pathforge-windows.zip build/windows/Pathforge.exe
"$GODOT" --headless --path . --import > build/log.txt 2>&1
"$GODOT" --headless --path . --export-release macOS >> build/log.txt 2>&1
"$GODOT" --headless --path . --export-release Windows >> build/log.txt 2>&1
for f in build/Pathforge-mac.zip build/windows/Pathforge.exe; do
	[ -s "$f" ] || { echo "FAILED: $f was not built, see build/log.txt"; exit 1; }
done
cp tools/README-players.txt build/README.txt
(cd build && zip -qj Pathforge-mac.zip README.txt && zip -qj Pathforge-windows.zip windows/Pathforge.exe README.txt)
ls -lh build/*.zip
