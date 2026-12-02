#!/bin/zsh
# Starts Mazebelt from a local Mazebelt.app (a renamed copy of Godot, so the dock and the
# menu bar say "Mazebelt" with the game's icon). Builds that app first if it is missing.
# Usage: tools/start.sh [extra Godot args]
set -e
cd "$(dirname "$0")/.."
GODOT_APP="${GODOT_APP:-$HOME/Downloads/Godot.app}"
APP=.launcher/Mazebelt.app
if [ ! -x "$APP/Contents/MacOS/Mazebelt" ]; then
	mkdir -p .launcher
	rm -rf "$APP"
	cp -R "$GODOT_APP" "$APP"
	mv "$APP/Contents/MacOS/Godot" "$APP/Contents/MacOS/Mazebelt"
	P="$APP/Contents/Info.plist"
	/usr/libexec/PlistBuddy -c "Set :CFBundleName Mazebelt" -c "Set :CFBundleExecutable Mazebelt" \
		-c "Set :CFBundleIdentifier se.mazebelt.dev" -c "Set :CFBundleIconFile Mazebelt.icns" "$P"
	/usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName Mazebelt" "$P" 2>/dev/null \
		|| /usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string Mazebelt" "$P"
	ICONSET=$(mktemp -d)/Mazebelt.iconset
	mkdir -p "$ICONSET"
	for s in 16 32 64 128 256 512; do
		sips -z $s $s icon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
		sips -z $((s * 2)) $((s * 2)) icon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
	done
	iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/Mazebelt.icns"
	codesign --force --deep -s - "$APP"
fi
pkill -f "MacOS/(Godot|Pathforge|Mazebelt) --path \.$" || true
("$APP/Contents/MacOS/Mazebelt" --path . "$@" > /dev/null 2>&1 &)
