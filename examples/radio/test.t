Only some functions of a program are proved. The report says which

  $ . ../test.sh
  $ check radio.ml
  Both AnTT kernels checked 3 claims without axioms.
  radio.ml
       5  nonnegative  safety by Vox
       8  correct  safety by Vox
      13  limit  contract by Vox
  Radio selects limit. Checked source includes nonnegative, correct, limit.
    display at line 3 is outside the proof.
    initializer at line 18 is outside the proof.
  limit ensures correct
  $ check radio.ml --summary
  Target functions with a direct claim
      3 / 4    radio.ml (reused)
               Radio selects limit. Checked source includes nonnegative, correct, limit.
                 display at line 3 is outside the proof.
                 initializer at line 18 is outside the proof.
               No direct claim for display
  3 of 4 target functions have a direct claim.
  Generated claims 3, hand proofs 0, author's laws 0.
  Counts exclude scheduler claims and provider copies.
  Omit --summary for the claims, assumptions and proof locations.
  $ cp tests/native.ml native.ml
  $ run native radio.ml
  10003 volume checks passed

The object that was checked is the program itself

  $ checked=$(vox build radio.ml 2> /dev/null)
  $ ocamlfind ocamlopt -O3 "$checked/radio.cmx" -o listen
  $ for n in -7 35 113; do ./listen $n; done
  volume 0
  volume 35
  volume 100

Another selection, or another line outside it, gets a proof of its own

  $ edit radio.ml '[@@@vox.only' '[@@@vox.only correct]
  > [@@@vox.only'
  $ check radio.ml
  Both AnTT kernels checked 3 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  radio.ml
       6  nonnegative  safety by Vox
       9  correct  safety by Vox
      14  limit  contract by Vox
  Radio selects correct, limit. Checked source includes nonnegative, correct, limit.
    display at line 4 is outside the proof.
    initializer at line 19 is outside the proof.
  limit ensures correct
  $ restore radio.ml
  $ edit radio.ml 'printf "volume' 'printf "radio'
  $ test "$(vox build radio.ml 2> /dev/null)" != "$checked"
  $ restore radio.ml
  $ test "$(vox build radio.ml 2> /dev/null)" = "$checked"

A wrong limit, a wrong helper, and two things that cannot be proved

  $ edit radio.ml '100 then 100' '100 then 99'
  $ vox diagnose radio.ml --run
  radio.ml:14:3: V110 limit with n = 101 fails because the result violates correct(101, 99). Native test correct returned false. Native call produced 99.
  [1]
  $ restore radio.ml
  $ edit radio.ml 'if n < 0 then 0 else n' 'if n < 0 then 1 else n'
  $ vox diagnose radio.ml --run
  radio.ml:14:3: V110 limit with n = -1 fails because the result violates correct(-1, 1). Native test correct returned false. Native call produced 1.
  [1]
  $ restore radio.ml
  $ edit radio.ml 'only limit' 'only display'
  $ check radio.ml
  radio.ml:16:1: V201 a Vox annotation is outside the selection. Include its function with [@@@vox.only name]
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore radio.ml
  $ echo 'let hidden (b : bool) = b [@@vox.check]' >> radio.ml
  $ check radio.ml
  radio.ml:22:27: V201 a Vox annotation is outside the selection. Include its function with [@@@vox.only name]
  Vox cannot check this construct yet. No proof was issued.
  [1]

A check never runs the program

  $ cat > inert.ml <<'EOF'
  > [@@@vox.only same]
  > let same (b : bool) = b = b [@@vox.check]
  > let () = close_out (open_out "it-ran")
  > EOF
  $ check inert.ml
  Both AnTT kernels checked 1 claim without axioms.
  inert.ml
       2  same  property by Vox
  Inert selects same. Checked source includes same.
    initializer at line 3 is outside the proof.
  $ test ! -e it-ran
  $ ocamlfind ocamlopt -O3 "$(vox build inert.ml 2> /dev/null)/inert.cmx" -o inert && ./inert && ls it-ran
  it-ran
