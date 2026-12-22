#!/bin/zsh
# Starts Pathforge from a local Pathforge.app (a renamed copy of Godot, so the dock and the
# menu bar say "Pathforge" with the game's icon). Builds that app first if it is missing or has
# an older icon.
# Usage: tools/start.sh [extra Godot args]
set -e
cd "$(dirname "$0")/.."
GODOT_APP="${GODOT_APP:-$HOME/Downloads/Godot.app}"
APP=.launcher/Pathforge.app
if [ ! -x "$APP/Contents/MacOS/Pathforge" ] || [ icon.png -nt "$APP/Contents/Resources/Pathforge.icns" ]; then
	mkdir -p .launcher
	rm -rf "$APP"
	cp -R "$GODOT_APP" "$APP"
	mv "$APP/Contents/MacOS/Godot" "$APP/Contents/MacOS/Pathforge"
	P="$APP/Contents/Info.plist"
	/usr/libexec/PlistBuddy -c "Set :CFBundleName Pathforge" -c "Set :CFBundleExecutable Pathforge" \
		-c "Set :CFBundleIdentifier se.pathforge.dev" -c "Set :CFBundleIconFile Pathforge.icns" "$P"
	/usr/libexec/PlistBuddy -c "Delete :CFBundleIconName" "$P" 2>/dev/null || true  # Godot's own icon
	/usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName Pathforge" "$P" 2>/dev/null \
		|| /usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string Pathforge" "$P"
	ICONSET=$(mktemp -d)/Pathforge.iconset
	mkdir -p "$ICONSET"
	for s in 16 32 64 128 256 512; do
		sips -z $s $s icon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
		sips -z $((s * 2)) $((s * 2)) icon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
	done
	iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/Pathforge.icns"
	codesign --force --deep -s - "$APP"
fi
pkill -f "MacOS/(Godot|Pathforge|Mazebelt) --path \.$" || true
("$APP/Contents/MacOS/Pathforge" --path . "$@" > /dev/null 2>&1 &)
