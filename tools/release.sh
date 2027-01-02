#!/bin/zsh
# Publishes a version of the game: tools/release.sh 0.5.0
# What is new in it is read from game/patch_notes.json, where it must stand first.
# Builds it, tries whether the games already out there can take it, puts the downloads and the pack
# that those games fetch on GitHub as a release, and writes the number, the sizes and the pack on the
# web page. Commit and push site/ and project.godot afterwards: the page goes out with the push, and
# then every game out there updates itself. A version that is out is never changed.
# The third number is for fixes and small changes: saved games go on in it (0.8.4 -> 0.8.5). New rules, buildings
# or quests that a game which is going on should not get need a new second number (0.9.0).
# To try the builds first: tools/release.sh 0.5.0 --build, and then BUILT=1 tools/release.sh 0.5.0
# publishes the very same files.
set -e
cd "$(dirname "$0")/.."
VERSION=${1:?Which version? For example: tools/release.sh 0.5.0}
NEWS=$(python3 -I - "$VERSION" <<'END'
import json, sys
notes = json.load(open("game/patch_notes.json"))
if sys.argv[1] == next(iter(notes)):
    print("\n".join("- " + line for line in notes[sys.argv[1]]["notes"]))
END
)
[ -n "$NEWS" ] || { echo "Write what is new in $VERSION first, at the top of game/patch_notes.json."; exit 1; }
GODOT="${GODOT:-$HOME/Downloads/Godot.app/Contents/MacOS/Godot}"
KIND=$("$GODOT" --version | cut -d. -f1,2)  # packs are made for one kind of engine
FIRST=0.4.0                                 # the oldest app of that kind that players may have
if grep -qs "\"$VERSION\"" site/versions.json; then
	echo "$VERSION is out already. Give this one a new number."; exit 1
fi
sed -i '' -E "s|^config/version=.*|config/version=\"$VERSION\"|" project.godot
[ -n "$BUILT" ] || tools/build.sh
[ "$2" != --build ] || exit 0

app=build/apps/$FIRST
if [ $VERSION = $FIRST ]; then  # there is no older one
	rm -rf $app && mkdir -p $app && cp build/Pathforge-mac.zip $app/
elif [ ! -f $app/Pathforge-mac.zip ]; then
	gh release download "v$FIRST" --pattern Pathforge-mac.zip --dir $app
fi
[ -d $app/Pathforge.app ] || ditto -x -k $app/Pathforge-mac.zip $app
tools/test_updates.py $app/Pathforge.app/Contents/MacOS/Pathforge build/update.pck

gh release view "v$VERSION" > /dev/null 2>&1 || gh release create "v$VERSION" \
	--target "$(git rev-parse HEAD)" --title "Pathforge $VERSION" --notes "$NEWS"  # the tag marks what was built
gh release upload "v$VERSION" build/Pathforge-mac.zip build/Pathforge-windows.zip build/update.pck --clobber
gh release view "v$VERSION" --json url,assets --jq '.url, (.assets[] | "\(.name) \(.size)")'

for system in mac windows; do
	size=$(( ($(stat -f %z build/Pathforge-$system.zip) + 500000) / 1000000 ))
	sed -i '' -E "s|(data-size=\"$system\">)[^<]*|\1$size MB|" site/index.html
done
sed -i '' -E "s|(data-version>)[^<]*|\1$VERSION|" site/index.html
python3 -I - "$VERSION" "$KIND" <<'END'
import hashlib, html, json, pathlib, re, sys
version, kind = sys.argv[1:]
pack = pathlib.Path("build/update.pck").read_bytes()
page = pathlib.Path("site/versions.json")
versions = json.loads(page.read_text()) if page.exists() else {}
versions.setdefault(version, {})[kind] = {
    "url": f"https://github.com/sirfncy/pathforge/releases/download/v{version}/update.pck",
    "size": len(pack), "sha256": hashlib.sha256(pack).hexdigest()}
notes = json.loads(pathlib.Path("game/patch_notes.json").read_text())
versions[version]["notes"] = notes[version]["notes"]
page.write_text(json.dumps(versions, indent="\t", ensure_ascii=False) + "\n")
# The latest few on the web page.
rows = "".join(f"\t\t\t<h3>{v} <small>{n['date']}</small></h3>\n\t\t\t<ul>\n"
               + "".join(f"\t\t\t\t<li>{html.escape(line, quote=False)}</li>\n" for line in n["notes"]) + "\t\t\t</ul>\n"
               for v, n in list(notes.items())[:4])
page = pathlib.Path("site/index.html")
page.write_text(re.sub(r"(<!-- notes -->\n).*?(\t*<!-- /notes -->)", lambda m: m[1] + rows + m[2], page.read_text(), flags=re.S))
END
git --no-pager diff --stat -- site project.godot
