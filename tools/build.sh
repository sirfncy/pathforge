#!/bin/zsh
# Builds the versions to share: build/Pathforge-mac.zip and build/Pathforge-windows.zip, and
# build/update.pck, the pack that games already out there fetch.
# The app is only a shell (shell/) round such a pack: see "Versions" in docs/DESIGN.md.
# Needs Godot's export templates (Godot: Editor > Manage Export Templates).
#   tools/build.sh           the version in project.godot
#   tools/build.sh 0.4.0     says it is that one (to try updates, see tools/test_updates.py)
set -e
cd "$(dirname "$0")/.."
VERSION=${1:-$(sed -n -E 's/^config\/version="(.*)"/\1/p' project.godot)}
GODOT="${GODOT:-$HOME/Downloads/Godot.app/Contents/MacOS/Godot}"
SHELL_DIR=build/shell
setopt nullglob
rm -rf $SHELL_DIR $SHELL_DIR-* build/windows build/update.pck build/Pathforge-mac.zip build/Pathforge-windows.zip
mkdir -p $SHELL_DIR/shell $SHELL_DIR/assets/ui build/windows
touch build/.gdignore
{
	# The game itself. The Mac's preset has the pictures for both systems.
	"$GODOT" --headless --path . --import
	"$GODOT" --headless --path . --export-pack macOS build/update.pck
	# The shell: a project of its own, with the game's settings, that holds that pack and starts it.
	cp build/update.pck $SHELL_DIR/game.pck
	cp shell/boot.gd shell/boot.tscn $SHELL_DIR/shell/
	cp icon.png $SHELL_DIR/
	cp assets/ui/splash.png* $SHELL_DIR/assets/ui/
	sed -E -e 's|^run/main_scene=.*|run/main_scene="res://shell/boot.tscn"|' \
		-e "s|^config/version=.*|config/version=\"$VERSION\"|" project.godot > $SHELL_DIR/project.godot
	sed -E -e 's|^include_filter=.*|include_filter="game.pck"|' -e 's|^exclude_filter=.*|exclude_filter=""|' \
		-e 's|^export_path="build/|export_path="../|' export_presets.cfg > $SHELL_DIR/export_presets.cfg
	"$GODOT" --headless --path $SHELL_DIR --import
	for system in macOS Windows; do  # side by side, each in a project of its own
		cp -R $SHELL_DIR $SHELL_DIR-$system
		"$GODOT" --headless --path $SHELL_DIR-$system --export-release $system &
	done
	wait
	rm -rf $SHELL_DIR-macOS $SHELL_DIR-Windows
} > build/log.txt 2>&1
for f in build/update.pck build/Pathforge-mac.zip build/windows/Pathforge.exe; do
	[ -s "$f" ] || { echo "FAILED: $f was not built, see build/log.txt"; exit 1; }
done
tools/exe_icon.py build/windows/Pathforge.exe
cp tools/README-players.txt build/README.txt
(cd build && zip -qj Pathforge-mac.zip README.txt && zip -qj Pathforge-windows.zip windows/Pathforge.exe README.txt)
ls -lh build/*.zip build/update.pck
