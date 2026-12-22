#!/bin/zsh
# Plays the Windows build (build/Pathforge-windows.zip, from tools/build.sh) on one of GitHub's
# Windows machines and fetches its pictures and logs to build/windows-test. Needs `gh`.
set -e
cd "$(dirname "$0")/.."
gh release view test-build > /dev/null 2>&1 || gh release create test-build --prerelease --title "Test build" --notes "For the Windows test."
gh release upload test-build build/Pathforge-windows.zip --clobber
gh workflow run windows.yml --ref main
sleep 8
run=$(gh run list --workflow windows.yml --limit 1 --json databaseId --jq '.[0].databaseId')
gh run watch "$run" --interval 15 > /dev/null || true
gh release delete test-build --cleanup-tag --yes  # it was only for the test
rm -rf build/windows-test
gh run download "$run" --name windows --dir build/windows-test
ls build/windows-test
