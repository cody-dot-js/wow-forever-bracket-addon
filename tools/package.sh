#!/bin/sh
# Builds the release zip: dist/Bracket-<version>.zip, with one top folder
# `Bracket` that holds only the files the game needs. Tests, tools, and docs
# stay out (see .gitattributes). The zip comes from the last commit, not from
# the working tree.
#
# Usage: tools/package.sh
set -eu

cd "$(dirname "$0")/.."
version=$(sed -n 's/^## Version: *//p' Bracket.toc | tr -d '\r')
[ -n "$version" ] || { echo "No '## Version:' line in Bracket.toc" >&2; exit 1; }

zip="dist/Bracket-$version.zip"
mkdir -p dist
rm -f "$zip"
git archive --format=zip --prefix=Bracket/ -o "$zip" HEAD

# Validate the zip: the exact file list, and each file the .toc loads.
expected="Bracket/
Bracket/Bracket.lua
Bracket/Core.lua
Bracket/Data.lua
Bracket/LICENSE
Bracket/README.md
Bracket/Bracket.toc"
actual=$(unzip -Z1 "$zip" | LC_ALL=C sort)
if [ "$actual" != "$(printf '%s\n' "$expected" | LC_ALL=C sort)" ]; then
  echo "Unexpected files in $zip:" >&2
  echo "$actual" >&2
  exit 1
fi
for file in $(grep -v '^##' Bracket.toc | tr -d '\r' | grep -v '^$'); do
  echo "$actual" | grep -qx "Bracket/$file" || { echo "$file is in Bracket.toc but not in $zip" >&2; exit 1; }
done

echo "$zip ($(wc -c < "$zip" | tr -d ' ') bytes)"
