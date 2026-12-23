# What the tests of the examples share. Each one reads this file first.

# Dune gives a test links to its files, and Vox only reads regular ones.
find . ! -name '*.t' -type l | while read -r f; do cp -L "$f" "$f.copy" && mv -f "$f.copy" "$f" && chmod +w "$f"; done

# Messages about options look different in a terminal with colours.
export TERM=dumb

# Print a file, or - for the input, with one piece of text replaced. It must be there exactly once.
change() {
  text=$(cat "$1"; echo .)
  before=${text%%"$2"*}
  after=${text#*"$2"}
  if [ "$before" = "$text" ]; then echo "$1 does not have $2" >&2; return 1; fi
  case $after in *"$2"*) echo "$1 has $2 more than once" >&2; return 1 ;; esac
  printf '%s' "$before$3${after%.}"
}

# Do that in place, or take a file away, until [restore].
edit() {
  [ -f "$1.saved" ] || cp "$1" "$1.saved"
  change "$1" "$2" "$3" > "$1.new" && mv "$1.new" "$1"
}
hide() { if [ -f "$1.saved" ]; then rm "$1"; else mv "$1" "$1.saved"; fi; }
restore() { mv -f "$1.saved" "$1"; }

# Check a file or a project. The assumptions and the folder are in every report, so leave them out.
check() {
  vox check "$@" > report 2>&1; code=$?
  grep -v '^Assumes \|^Proof directory \|^ *Link directory ' report
  rm report
  return $code
}

# Compile a program with the objects that Vox checked, and run it with 1, 2, 4 and 8 domains.
# Every answer must be the same. A target is a file, a project, or 'FILE --using LIBRARY'.
run() {
  program=$1; shift
  printf -- '-I\0.\0' > objects
  for target; do
    folder=$(vox build $target 2> /dev/null) || { echo "$target has no proof"; return 1; }
    if [ -f "$folder/link.args0" ]; then cat "$folder/link.args0" >> objects; continue; fi
    printf -- '-I\0%s\0' "$folder" >> objects
    libraries=$(echo "$target" | sed 's/^[^ ]*//; s/--using//g; s/\.ml//g')
    for name in aurox aurox__Parallel aurox__Scheduler $libraries "${target%%.ml*}"; do
      [ ! -f "$folder/$name.cmx" ] || grep -qa "/$name\.cmx" objects || printf '%s\0' "$folder/$name.cmx" >> objects
    done
  done
  # A program can use the library itself, when the checked file doesn't.
  if grep -q Aurox "$program.ml" && ! grep -qa /aurox.cmx objects; then compiler='ocamlfind ocamlopt -package aurox -linkpkg'; else compiler=ocamlopt.opt; fi
  xargs -0 sh -c 'program=$1; compiler=$2; shift 2; $compiler -O3 "$@" "$program.ml" -o "$program.exe"' sh "$program" "$compiler" < objects || return 1
  for domains in 1 2 4 8; do
    LEANOX_MAX_DOMAINS=$domains "./$program.exe" > "answer$domains" 2>&1 || echo "exit code $? with $domains domains"
    cmp answer1 "answer$domains"
  done
  cat answer1
  rm answer? objects
}
