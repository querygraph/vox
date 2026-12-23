#!/bin/sh
# Check that example/typesec.tar.gz has the files of TypeSec 1.1.0.
#   sh editors/vscode/dev/typesec.sh TYPESEC_CHECKOUT
set -eu
release=7bfeef2dc4a7f25f168d73db6b1b9dfee1affb90
archive=$(cd "$(dirname "$0")/../example" && pwd)/typesec.tar.gz
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT
mkdir "$work/released"
tar xzf "$archive" -C "$work"
git -C "$1" archive "$release" LICENSE oxcaml | tar xf - -C "$work/released"
mv "$work/released/LICENSE" "$work/released/oxcaml/LICENSE"
cd "$work/typesec"
find . -type f | while read -r file; do cmp "$file" "$work/released/oxcaml/$file"; done
echo "$(find . -type f | wc -l | tr -d ' ') files are those of TypeSec 1.1.0"
