#!/bin/zsh
# Publishes a version of the game: tools/release.sh 0.2.0 "What is new."
# Builds it for Mac and Windows, puts both on GitHub as a release (the web page's buttons always
# lead to the newest one) and writes the number and the sizes on the page. Commit and push site/
# and export_presets.cfg afterwards: the page goes out with the push.
# To try the builds first: tools/release.sh 0.2.0 --build, and then BUILT=1 tools/release.sh 0.2.0 "…"
# publishes the very same files.
set -e
cd "$(dirname "$0")/.."
VERSION=${1:?Which version? For example: tools/release.sh 0.2.0 \"What is new.\"}
NEWS=${2:-Early build.}
sed -i '' -E -e "s#^(application/(short_)?version)=.*#\1=\"$VERSION\"#" \
	-e "s#^(application/(file|product)_version)=.*#\1=\"$VERSION.0\"#" export_presets.cfg
[ -n "$BUILT" ] || tools/build.sh
[ "$2" != --build ] || exit 0
for system in mac windows; do
	size=$(( ($(stat -f %z build/Pathforge-$system.zip) + 500000) / 1000000 ))
	sed -i '' -E "s|(data-size=\"$system\">)[^<]*|\1$size MB|" site/index.html
done
sed -i '' -E "s|(data-version>)[^<]*|\1$VERSION|" site/index.html
gh release view "v$VERSION" > /dev/null 2>&1 || gh release create "v$VERSION" --title "Pathforge $VERSION" --notes "$NEWS"
gh release upload "v$VERSION" build/Pathforge-mac.zip build/Pathforge-windows.zip --clobber
gh release view "v$VERSION" --json url,assets --jq '.url, (.assets[] | "\(.name) \(.size)")'
