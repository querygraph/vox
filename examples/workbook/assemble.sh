#!/bin/sh
# Copy the independent modules of the Guide into one ordinary project, in a new folder.
set -eu
test $# = 1 || { echo "Usage: sh examples/workbook/assemble.sh NEW-FOLDER" >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
mkdir "$1"   # never replace proofs that somebody edited
cp "$here/main.ml" "$1/"
list=
# A module, or module:provider
for name in programs/shapes programs/signals circuit/circuit:polarity circuit/polarity \
    bounds/arrays bounds/choice bounds/counter bounds/cursor parallel/pair parallel/samples \
    arithmetic/adjust arithmetic/share arithmetic/window station/fan:wire station/lamp:wire station/sensor station/wire \
    data/channel data/pack optional/cell optional/lookup optional/readings contracts/counts contracts/index contracts/rate \
    dispatch/catalog:shelf dispatch/dispatch:shelf dispatch/shelf records/badge album/album pipeline/pipeline \
    columns/columns inbox/inbox timers/timers pools/batches duals/duals teams/roster:badge settings/decoder \
    sensors/gauge sensors/survey:gauge bands/band quotas/quota inventory/bins pixels/rgb; do
  source=${name%:*}
  file=${source#*/}
  for path in "$here/../$source".ml "$here/../$source".mli "$here/../$source".antt; do
    test ! -e "$path" || cp -n "$path" "$1/"
  done
  case $name in
    *:*) entry="{\"file\": \"$file.ml\", \"using\": \"${name#*:}.ml\"}" ;;
    *) entry="\"$file.ml\"" ;;
  esac
  list="$list${list:+,
}    $entry"
done
printf '{\n  "modules": [\n%s\n  ]\n}\n' "$list" > "$1/vox.project.json"
