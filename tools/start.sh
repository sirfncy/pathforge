#!/bin/zsh
# Starts PathForge from a local PathForge.app (a renamed copy of Godot, so the dock and the
# menu bar say "PathForge" with the game's icon). Builds that app first if it is missing.
# Usage: tools/start.sh [extra Godot args]
set -e
cd "$(dirname "$0")/.."
GODOT_APP="${GODOT_APP:-$HOME/Downloads/Godot.app}"
APP=.launcher/PathForge.app
if [ ! -x "$APP/Contents/MacOS/PathForge" ]; then
	mkdir -p .launcher
	rm -rf "$APP"
	cp -R "$GODOT_APP" "$APP"
	mv "$APP/Contents/MacOS/Godot" "$APP/Contents/MacOS/PathForge"
	P="$APP/Contents/Info.plist"
	/usr/libexec/PlistBuddy -c "Set :CFBundleName PathForge" -c "Set :CFBundleExecutable PathForge" \
		-c "Set :CFBundleIdentifier se.pathforge.dev" -c "Set :CFBundleIconFile PathForge.icns" "$P"
	/usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName PathForge" "$P" 2>/dev/null \
		|| /usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string PathForge" "$P"
	ICONSET=$(mktemp -d)/PathForge.iconset
	mkdir -p "$ICONSET"
	for s in 16 32 64 128 256 512; do
		sips -z $s $s icon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
		sips -z $((s * 2)) $((s * 2)) icon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
	done
	iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/PathForge.icns"
	codesign --force --deep -s - "$APP"
fi
pkill -f "MacOS/(Godot|PathForge) --path \.$" || true
("$APP/Contents/MacOS/PathForge" --path . "$@" > /dev/null 2>&1 &)
