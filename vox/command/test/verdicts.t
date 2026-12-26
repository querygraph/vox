One verdict on every function, for other programs. The format is `verdicts-1`

  $ verdicts() { vox verdicts "$1" | sed 's/{"file":[^}]*"function"/\n&/g'; }
  $ cat > dial.ml <<'EOF'
  > let small (x : int) = x < 100
  > let larger (x : int) out = out > x
  > let up x = x + 1 [@@vox.requires small] [@@vox.ensures larger]
  > let rec even n = if n <= 0 then true else odd (n - 1)
  > and odd n = if n <= 0 then false else even (n - 1)
  > EOF
  $ verdicts dial.ml
  {"format":"verdicts-1","tool":"vox","functions":[
  {"file":"dial.ml","function":"small","line":1,"verdict":"proved","given":[],"asked":[{"text":"safe","verdict":"proved"}],"why":[]},
  {"file":"dial.ml","function":"larger","line":2,"verdict":"proved","given":[],"asked":[{"text":"safe","verdict":"proved"}],"why":[]},
  {"file":"dial.ml","function":"up","line":3,"verdict":"proved","given":["requires small"],"asked":[{"text":"safe","verdict":"proved"},{"text":"ensures larger","verdict":"proved"}],"why":[]},
  {"file":"dial.ml","function":"even","line":4,"verdict":"proved","given":[],"asked":[{"text":"safe","verdict":"proved"}],"why":[]},
  {"file":"dial.ml","function":"odd","line":5,"verdict":"proved","given":[],"asked":[{"text":"safe","verdict":"proved"}],"why":[]}]}

The rules can be in the interface

  $ sed -i.old 's/ \[@@vox.*//' dial.ml
  $ cat > dial.mli <<'EOF'
  > val small : int -> bool
  > val larger : int -> int -> bool
  > val up : int -> int [@@vox.requires small] [@@vox.ensures larger]
  > EOF
  $ verdicts dial.ml | grep up
  {"file":"dial.ml","function":"up","line":3,"verdict":"proved","given":["requires small"],"asked":[{"text":"safe","verdict":"proved"},{"text":"ensures larger","verdict":"proved"}],"why":[]},

A mistake is in one function, and the others wait for it

  $ cat > wrong.ml <<'EOF'
  > let same (x : int) = x = x [@@vox.check]
  > let small (x : int) = x < 5 [@@vox.check]
  > EOF
  $ verdicts wrong.ml
  {"format":"verdicts-1","tool":"vox","functions":[
  {"file":"wrong.ml","function":"same","line":1,"verdict":"unknown","given":[],"asked":[{"text":"safe","verdict":"unknown"},{"text":"check","verdict":"unknown"}],"why":[{"cause":"a counterexample","message":"small with x = 5 fails because the checked property returns false.","file":"wrong.ml","line":2}]},
  {"file":"wrong.ml","function":"small","line":2,"verdict":"refuted","given":[],"asked":[{"text":"safe","verdict":"unknown"},{"text":"check","verdict":"unknown"}],"why":[{"cause":"a counterexample","message":"small with x = 5 fails because the checked property returns false.","file":"wrong.ml","line":2}]}]}

Vox can't read this, so it says nothing of any function. The cause has no name from this file

  $ cat > sorted.ml <<'EOF'
  > let same (x : int) = x = x [@@vox.check]
  > let sorted (l : int list) = List.sort compare l
  > EOF
  $ verdicts sorted.ml | grep -o '"cause":"[^"]*"'
  "cause":"unsupported callee Stdlib.List.sort in a pure module"
  "cause":"unsupported callee Stdlib.List.sort in a pure module"

Without a list of the functions there is no report

  $ echo 'let f x = =' > broken.ml
  $ vox verdicts broken.ml
  broken.ml:1:11: V202 Error: Syntax error
  [1]
