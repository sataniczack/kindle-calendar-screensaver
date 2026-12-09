#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cp "$root"/plugin/* "$root"/tests/test-* "$tmp"/
cd "$tmp"
sh -n native-daily-v4.sh
texlua test-ko.lua
bash test-native.sh
bash test-direct-events.sh
bash test-boot.sh
