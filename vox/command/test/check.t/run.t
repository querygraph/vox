The compiler and both kernels work.

  $ vox doctor --editor --json | grep -o '"ok":[a-z]*'
  "ok":true
  "ok":true

These programs don't get a proof. Vox says where and why.

  $ for file in *.ml; do echo "$file"; vox check $file -j 2; echo "  exit $?"; done 2>&1
  axiom.ml
  V301 Vox check failed. write at least one law_function or proof_function : ... in axiom.antt naming an exported function
    exit 1
  badproof.ml
  badproof.antt:4:17: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_twice`: expected type `vox.Code.twice x ≡ true`, but this has type `vox.Code.twice x ≡ vox.Code.twice x`
    computed as far as they go, the two types differ only where one has `true` (expected) and the other has `(vox.Code.same (vox.Code.flip (vox.Code.flip x)) x)` (found)
    (to paste this, add: from std.Bool use true; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
    exit 1
  hole.ml
  hole.antt:2:17: V302 Unfinished AnTT goal ? in `proof_twice`
      x : vox.Code.t
    ⊢ vox.Code.twice x ≡ true  (unfolded: Path Bool (vox.Code.same (vox.Code.flip (vox.Code.flip x)) x) true)  (`vox.Code.flip x` computes no further: `vox.Code.flip` matches on `x`)
      (to paste this, add: from std.Bool use Bool, true; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
    exit 1
  lists.ml
  lists.ml:1:1: V201 unsupported type Stdlib.ref in a pure module
  Vox cannot check this construct yet. No proof was issued.
    exit 1
  name.ml
  name.antt:1:1: V301 no generated obligation for nothing in this module
    exit 1
  never.ml
  never.ml:3:26: V302 AnTT could not prove wrong A B ≡ true. TypeMismatch: in `check_wrong`: expected type `wrong A B ≡ true`, but this has type `wrong A B ≡ wrong A B` Run vox model never.ml --goal wrong for the full goal.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose never.ml --run
    exit 1
  open_.ml
  open_.ml:1:11: V302 f needs a proof of a true result on this path. Use vox model open_.ml --goal f for a template.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose open_.ml --run
    exit 1
  plain.ml
  V301 Vox check failed. mark a Boolean property with [@@vox.check] or write a law in plain.antt
    exit 1
  plus.ml
  plus.ml:1:11: V110 f with x = max_int fails because max_int + 1 wraps to min_int.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose plus.ml --run
    exit 1
  syntax.ml
  syntax.ml:1:11: V202 Error: Syntax error
    exit 1
  typed.ml
  typed.ml:1:15: V202 Error: The constructor true has type bool
         but an expression was expected of type int
    exit 1

The proof budget ran out. That is no answer about the program, so the exit code is 2.

  $ cp long.txt long.ml; vox check long.ml --cases 1
  long.ml:1:1: V402 machine proof needs more execution paths, raise --cases
  The proof budget ran out. The result is inconclusive.
  [2]

A correct module. Vox keeps the result, and audits it before it uses it again.

  $ cp good.txt good.ml
  $ vox check good.ml --only limit | grep -v ' in \| directory\|^Proof'
  Both AnTT kernels checked 2 claims without axioms.
  good.ml
       1  small  safety by Vox
       3  limit  contract by Vox
  Good selects limit. Checked source includes small, limit.
    other at line 6 is outside the proof.
  limit ensures small
  $ vox check good.ml --only limit | grep Reused | sed 's/ in .*//'
  Reused local evidence for 2 claims checked by both AnTT kernels without axioms.
  $ vox check good.ml --only limit --expect 'Good.limit ensures small' --summary
  Target functions with a direct claim
      2 / 3    good.ml (reused)
               Good selects limit. Checked source includes small, limit.
                 other at line 6 is outside the proof.
               No direct claim for other
  2 of 3 target functions have a direct claim.
  Generated claims 2, hand proofs 0, author's laws 0.
  Counts exclude scheduler claims and provider copies.
  Omit --summary for the claims, assumptions and proof locations.
  Confirmed Good.limit ensures small
  $ vox check good.ml --expect 'Good.limit ensures other'
  good.ml:3:1: V305 expected Good.limit ensures other, found ensures small
  [1]

An approved rule says exactly what was approved. The new rule accepts one more number.

  $ rule=$(vox check good.ml --review Good.limit --json | grep -o '"digest":"[0-9a-f]*","contract"' | cut -d'"' -f4)
  $ vox check good.ml --review Good.limit=$rule --summary > /dev/null; echo $?
  0
  $ sed -i.old 's/r <= 100/r <= 101/' good.ml
  $ vox check good.ml --review Good.limit=$rule 2>&1 | sed "s/[0-9a-f]\{64\}/DIGEST/g"
  good.ml:3:1: V306 changed contract for Good.limit. Inspect the predicates with --review Good.limit

The editor exports the approved rules of a project to a file. Vox holds the code to it.

  $ mkdir -p team/src; cp good.txt team/src/good.ml
  $ approve() { echo "{\"format\":\"approved-rules-1\",\"tool\":\"vox\",\"rules\":[$1]}" > team/rules.json; }
  $ rule() { echo "{\"file\":\"$1\",\"function\":\"$2\",\"digest\":\"$rule\"}"; }
  $ approve "$(rule src/good.ml limit)"
  $ vox check team/src/good.ml --approved team/rules.json | grep Approved
  Approved rules that still hold 1
  $ cp good.txt team/other.ml; approve "$(rule src/good.ml limit),$(rule other.ml limit)"
  $ vox check team/src/good.ml --approved team/rules.json | grep Approved
  Approved rules that still hold 1
  Approved rules of files outside this check 1
  $ vox check team/src/good.ml --approved team/rules.json --json | grep -o '"approvals.*' | cut -d']' -f1
  "approvals":[{"file":"src/good.ml","function":"limit","standing":"approved"},{"file":"other.ml","function":"limit","standing":"not checked"}
  $ cp -f good.ml team/src/good.ml
  $ vox check team/src/good.ml --approved team/rules.json > said 2>&1; echo $?
  1
  $ sed "s/[0-9a-f]\{64\}/DIGEST/" said
  src/good.ml:3:1: V306 limit has another rule than the one approved in rules.json. Use --review Good.limit to read it. Its digest is DIGEST

The digest in the message is the one of the rule as it is now. A person who wants that rule puts it into the file.

  $ (rule=$(grep -o '[0-9a-f]\{64\}' said); approve "$(rule src/good.ml limit)")
  $ vox check team/src/good.ml --approved team/rules.json | grep Approved
  Approved rules that still hold 1
  $ approve "$(rule src/good.ml limit),$(rule src/good.ml small),$(rule src/lost.ml limit)"
  $ vox check team/src/good.ml --approved team/rules.json 2>&1 | sed "s/[0-9a-f]\{64\}/DIGEST/"
  src/good.ml:3:1: V306 limit has another rule than the one approved in rules.json. Use --review Good.limit to read it. Its digest is DIGEST. Also look at small in src/good.ml, limit in src/lost.ml
  $ approve "$(rule ../good.ml limit)"; vox check team/src/good.ml --approved team/rules.json
  V301 Vox check failed. rules.json names ../good.ml in a way that isn't portable
  [1]
  $ echo '{}' > team/rules.json; vox check team/src/good.ml --approved team/rules.json
  V301 Vox check failed. rules.json doesn't have rules approved for Vox
  [1]

The code is held to the file as well. The report names a rule that the file doesn't have. With --strict
that is an error, which gives the line to add.

  $ approve ""; vox check team/src/good.ml --approved team/rules.json | tail -n 2
  Rules that rules.json doesn't have 1
    limit in src/good.ml
  $ vox check team/src/good.ml --approved team/rules.json --json | grep -o '"unapproved.*' | cut -d']' -f1
  "unapproved":[{"file":"src/good.ml","function":"limit"}
  $ vox check team/src/good.ml --approved team/rules.json --strict > said 2>&1; echo $?
  1
  $ sed "s/[0-9a-f]\{64\}/DIGEST/" said
  src/good.ml:3:1: V306 limit has a rule that rules.json doesn't have. Read it with --review Good.limit, and if it is the rule that you want, add {"file":"src/good.ml","function":"limit","digest":"DIGEST"} there
  $ approve "$(grep -o '{.*}' said),$(rule other.ml limit)"
  $ vox check team/src/good.ml --approved team/rules.json --strict | tail -n 4
  Approved rules that still hold 1
  Approved rules of files outside this check 1
    limit in other.ml
  This check has no rule without an approval.
  $ mkdir apart; approve ""; mv team/rules.json apart; vox check team/src/good.ml --approved apart/rules.json --strict
  V301 Vox check failed. rules.json has to be in a folder that holds good.ml, which has a rule
  [1]
  $ vox check team/src/good.ml --strict
  V301 Vox check failed. use --strict with --approved FILE
  [1]

A changed file no longer agrees with a proof that somebody kept.

  $ vox prove good.ml --out kept > /dev/null; vox verify kept --module good.ml
  Consistent with good.ml and its proof inputs.
  limit ensures small
  $ chmod +w good.ml; echo "(* new *)" >> good.ml; vox verify kept --module good.ml
  V301 Vox verify failed. edited source or different build inputs since this proof
  [1]

An editor names a file in its private folder, absolute or not, and one function.

  $ cp good.txt again.ml; cp good.txt "$TMPDIR/outside.ml"
  $ ask() { echo "{\"file\":\"$1\",\"only\":\"limit\",\"jobs\":2}"; }
  $ short() { grep -o '"phase".*\|"code":"[A-Z0-9]*"\|"kernels":\[[^]]*\]\|"message":"expected[^"]*"\|"error":"[^"]*"'; }
  $ { ask again.ml; ask "$PWD/again.ml"; ask "$TMPDIR/outside.ml"; } | vox editor --progress | short
  "phase":"inputs"}
  "phase":"compile"}
  "phase":"kernels"}
  "phase":"reuse"}
  "phase":"audit"}
  "kernels":["new","proved"]
  "phase":"inputs"}
  "phase":"audit"}
  "kernels":["new","proved"]
  "code":"V301"
  "error":"expected an OxCaml file in the editor snapshot"
