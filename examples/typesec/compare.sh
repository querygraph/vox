#!/bin/sh
# Compare verified.ml with the module that TypeSec published. The argument is a clone of TypeSec,
# which stays as it is.
set -eu
cd "$(dirname "$0")"
pin() { sed -n "s/.*\"$1\": \"\(.*\)\".*/\1/p" policy.json; }
git -C "$1" show "$(pin revision):$(pin path)" | cmp - verified.ml
echo "$(pin sha256)  verified.ml" | shasum -a 256 -c -
