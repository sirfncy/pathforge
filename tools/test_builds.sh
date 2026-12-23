#!/bin/zsh
# Has GitHub build what is pushed and play it on a Mac and a Windows PC, with real windows
# (.github/workflows/builds.yml), and fetches the pictures and logs to build/played. Needs `gh`.
#   tools/test_builds.sh '["windows-latest"]'     only there
set -e
cd "$(dirname "$0")/.."
gh workflow run builds.yml --ref main ${1:+-f machines="$1"}
sleep 8
run=$(gh run list --workflow builds.yml --limit 1 --json databaseId --jq '.[0].databaseId')
gh run watch "$run" --interval 20 > /dev/null || true
rm -rf build/played
gh run download "$run" --pattern 'played-*' --dir build/played
gh run view "$run" --json conclusion,url --jq '.conclusion, .url'
ls build/played/*
