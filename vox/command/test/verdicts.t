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

A mistake is in one function, and says nothing of the others

  $ cat > wrong.ml <<'EOF'
  > let same (x : int) = x = x [@@vox.check]
  > let small (x : int) = x < 5 [@@vox.check]
  > EOF
  $ verdicts wrong.ml
  {"format":"verdicts-1","tool":"vox","functions":[
  {"file":"wrong.ml","function":"same","line":1,"verdict":"proved","given":[],"asked":[{"text":"safe","verdict":"proved"},{"text":"check","verdict":"proved"}],"why":[]},
  {"file":"wrong.ml","function":"small","line":2,"verdict":"refuted","given":[],"asked":[{"text":"safe","verdict":"unknown"},{"text":"check","verdict":"unknown"}],"why":[{"cause":"a counterexample","message":"small with x = 5 fails because the checked property returns false.","file":"wrong.ml","line":2}]}]}

Vox can't read one function, and another one needs it. The cause has no name from this file

  $ cat > joined.ml <<'EOF'
  > let same (x : int) = x = x [@@vox.check]
  > let joined (l : int list) = List.merge compare l l
  > let kept l = List.length (joined l) = List.length l [@@vox.check]
  > EOF
  $ short() { vox verdicts "$1" | grep -o '"function":"[^"]*"\|"line":[0-9]*,"verdict":"[^"]*"\|"cause":"[^"]*"' | cut -d: -f2-; }
  $ short joined.ml
  "same"
  1,"verdict":"proved"
  "joined"
  2,"verdict":"unknown"
  "unsupported callee Stdlib.List.merge in a pure module"
  "kept"
  3,"verdict":"unknown"
  "unsupported callee Stdlib.List.merge in a pure module"

Functions that nothing is asked about, and one mistake among several properties

  $ cat > laws.ml <<'EOF'
  > let rec app a b = match a with [] -> b | x :: r -> x :: app r b
  > let rec rev l = match l with [] -> [] | x :: r -> app (rev r) [ x ]
  > let size (a : int list) b = List.length (app a b) = List.length a + List.length b [@@vox.check]
  > let kept (l : int list) = List.length (rev l) = List.length l [@@vox.check]
  > let wrong (l : int list) = List.length (rev l) < 3 [@@vox.check]
  > EOF
  $ short laws.ml
  "app"
  1,"verdict":"partial"
  "no claim of its own"
  "rev"
  2,"verdict":"partial"
  "no claim of its own"
  "size"
  3,"verdict":"proved"
  "kept"
  4,"verdict":"proved"
  "wrong"
  5,"verdict":"refuted"
  "a counterexample"
  $ vox check laws.ml --only kept | sed '/^Proof directory/d'
  Reused local evidence for 7 claims checked by both AnTT kernels without axioms.
  laws.ml
       1  app  no direct claim
       2  rev  no direct claim
       4  kept  property by Vox
  Laws selects kept. Checked source includes app, rev, kept.
    size at line 3 is outside the proof.
    wrong at line 5 is outside the proof.

Without a list of the functions there is no report

  $ echo 'let f x = =' > broken.ml
  $ vox verdicts broken.ml
  broken.ml:1:11: V202 Error: Syntax error
  [1]
