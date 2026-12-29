Named claims for a program that joins several verifiers. Its request says which functions, and what to prove

  $ mkdir -p shop/postage
  $ cat > shop/postage/rate.ml <<'END'
  > let valid subtotal = 0 <= subtotal
  > 
  > let standard subtotal fee =
  >   if subtotal >= 5000 then fee = 0 else fee = 499
  > 
  > let quote subtotal =
  >   if subtotal < 5000 then 499 else 0
  > END
  $ cat > shop/postage/rate.mli <<'END'
  > val valid : int -> bool
  > val standard : int -> int -> bool
  > val quote : int -> int [@@vox.requires valid] [@@vox.ensures standard]
  > END
  $ machine=$(ocamlopt.opt -config | sed -n 's/^architecture: //p' | sed 's/amd64/x86_64/;s/arm64/aarch64/')
  $ system=$(ocamlopt.opt -config | sed -n 's/^system: //p' | sed 's/macosx/macos/')
  $ request() {
  >   cat <<END
  > {"format":"engine-request-1","engine":"vox","operation":"$1","root":".","target":"$machine-$system","supplied":[],"saved":"$2",
  >  "units":[{"name":"quote","source":"postage/rate.ml","symbol":"quote"}],
  >  "claims":[{"name":"quote_standard","kind":"${3:-contract}","units":["quote"]}]}
  > END
  > }
  $ request check > check.json
  $ claims() { (cd "$1" && vox claims "../$2" --out "../$3" | sed 's/"roots":{[^}]*},//'); }
  $ claims shop check.json first
  {"format":"engine-run-1","exit":0,"changed":[]}
  $ grep '"verdict"\|"statement"\|"absent"\|"checkers"\|"tools": \[ ' first/result.json
      { "path": "postage/rate.antt", "absent": true },
      { "path": "postage/vox.project.json", "absent": true },
        "statement": "quote requires valid ensures standard\nlet standard subtotal fee =\n  if subtotal >= 5000 then fee = 0 else fee = 499\nlet valid subtotal = 0 <= subtotal\nrule 39fcaffd3f107df6e00142584e29a5526daaf46a6e66a7a5750b9124f846f921",
        "verdict": "proved",
        "checkers": [ "antt-new", "antt-proved" ],
        "tools": [ "ocaml", "antt", "antt-core", "antt-library" ],

The answer is the same in another folder, and a replay proves it again

  $ cp -r shop other
  $ request replay ../first > replay.json
  $ claims other replay.json second
  {"format":"engine-run-1","exit":0,"changed":[]}
  $ diff -r first second
  $ grep -rl "$PWD" first
  [1]

An answer for the wrong fee is a counterexample, and the old proof doesn't count any more

  $ sed -i.old 's/< 5000/< 5001/' other/postage/rate.ml
  $ claims other check.json wrong
  {"format":"engine-run-1","exit":1,"changed":[]}
  $ grep -A 1 '"witness"\|"message"\|"verdict"\|"tools": \[ ' wrong/result.json
        "verdict": "refuted",
        "contract": {
  --
        "witness": {
          "inputs": { "subtotal": "5000" },
  --
            "message": "quote with subtotal = 5000 fails because the result violates standard(5000, 499)."
          }
  --
        "tools": [ "ocaml" ],
        "antt": {},
  $ claims other replay.json third
  {"format":"engine-run-1","exit":2,"changed":["quote_standard/Rate/Code.antt","quote_standard/Rate/Code/Contract.antt","quote_standard/Rate/Code/Digits.antt","quote_standard/Rate/Code/Linear.antt","quote_standard/Rate/Code/Machine.antt","quote_standard/Rate/Lib.antt","result.json"]}
  $ request replay ../wrong > again.json
  $ claims other again.json fourth
  {"format":"engine-run-1","exit":1,"changed":[]}

A refuted claim always names the input, also when there is nothing to run

  $ mkdir -p spin/postage
  $ cat > spin/postage/rate.ml <<'END'
  > let rec quote fee = if fee = 0 then 0 else quote fee
  > END
  $ request check "" safety > spin.json
  $ claims spin spin.json endless
  {"format":"engine-run-1","exit":1,"changed":[]}
  $ grep -A 1 '"witness"\|"message"' endless/result.json
        "witness": { "inputs": { "fee": "1" }, "checked_by": [ "vox" ] },
        "why": [
  --
            "message": "quote with fee = 1 never ends, because it calls itself with the same arguments again."
          }

A weaker rule is another statement, although the promise has the same words

  $ sed -i.old 's/then fee = 0 else fee = 499/then fee >= 0 else fee >= 0/' other/postage/rate.ml
  $ claims other check.json weaker
  {"format":"engine-run-1","exit":0,"changed":[]}
  $ statement() { grep '"statement"' "$1/result.json"; }
  $ statement first
        "statement": "quote requires valid ensures standard\nlet standard subtotal fee =\n  if subtotal >= 5000 then fee = 0 else fee = 499\nlet valid subtotal = 0 <= subtotal\nrule 39fcaffd3f107df6e00142584e29a5526daaf46a6e66a7a5750b9124f846f921",
  $ statement weaker
        "statement": "quote requires valid ensures standard\nlet standard subtotal fee =\n  if subtotal >= 5000 then fee >= 0 else fee >= 0\nlet valid subtotal = 0 <= subtotal\nrule ef3573a4bc62296c3e03513723f5ac14f93ef2e1fbdb50840644f75fb6a0f67a",

A file that wasn't there is a change too

  $ echo '{"modules": ["rate.ml"]}' > shop/postage/vox.project.json
  $ claims shop replay.json fifth
  {"format":"engine-run-1","exit":2,"changed":["result.json"]}
  $ rm shop/postage/vox.project.json

Code that Vox can't read has no answer, but a claim about another function of the same request has one. A claim has to
be about what the function promises

  $ cp -r shop strange
  $ sed -i.old 's/499 else 0$/Obj.magic 499 else 0/' strange/postage/rate.ml
  $ sed 's/"units":\[{/&"name":"valid","source":"postage\/rate.ml","symbol":"valid"},{/;s/"claims":\[{/&"name":"valid_safe","kind":"safety","units":["valid"]},{/' check.json > both.json
  $ claims strange both.json both
  {"format":"engine-run-1","exit":2,"changed":[]}
  $ grep '"verdict"\|"message"\|"statement"' both/result.json
        "statement": "valid is safe\nrule 5bbf5235a9f0eb4a1235fabec7aaee38f21cdc3e3e15fea11e2eec9a95cd4803",
        "verdict": "proved",
        "statement": "quote requires valid ensures standard\nVox can't read what this means.",
        "verdict": "unknown",
            "message": "unsupported callee Stdlib.Obj.magic in a pure module"
  $ request check "" property > other.json
  $ claims shop other.json none
  V301 Vox claims failed. quote has a claim of the kind contract, not property
  $ claims shop check.json first
  V301 Vox claims failed. choose a new folder instead of ../first

Nothing outside the project is read, and nothing for another machine

  $ mkdir linked && ln -s "$PWD/shop/postage" linked/postage
  $ claims linked check.json none
  V301 Vox claims failed. postage/rate.ml leads somewhere else by a link
  $ sed 's/"target":"[^"]*"/"target":"vax-vms"/' check.json > vax.json
  $ claims shop vax.json none 2>&1 | sed "s/$machine-$system/MACHINE/"
  V301 Vox claims failed. this compiler is for MACHINE, not vax-vms
  $ sed 's/"supplied"/"flags":["-unsafe"],"supplied"/' check.json > flags.json
  $ claims shop flags.json none
  V301 Vox claims failed. unknown field flags in the request
  $ test -e none
  [1]
