Run the published command surface in a blank, isolated client.

  $ . ../test.sh
  $ check shapes.ml
  Both AnTT kernels checked 2 claims without axioms.
  shapes.ml
       5  mirror  author's law law_mirror in shapes.antt:5
      10  leftmost  no direct claim
      14  rightmost  author's law law_rightmost in shapes.antt:11
  $ run main shapes.ml
  c
  a
  d
  $ hide signals.antt
  $ hide signals.mli
  $ check signals.ml
  Both AnTT kernels checked 2 claims without axioms.
  signals.ml
       3  next  no direct claim
       9  advance  no direct claim
      13  drive  no direct claim
      19  cycles  property by Vox
      21  hold_blocks  property by Vox
  $ restore signals.antt
  $ check signals.ml
  Both AnTT kernels checked 3 claims without axioms.
  signals.ml
       3  next  no direct claim
       9  advance  no direct claim
      13  drive  author's law law_drive in signals.antt:6
      19  cycles  property by Vox
      21  hold_blocks  property by Vox
  $ edit shapes.ml 'mirror left' 'mirror right'
  $ check shapes.ml
  shapes.antt:8:5: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_mirror`: as printed, the two types first differ where one has `mirror (mirror (Branch l r))`
    (expected), at the start, and the other has `Branch (mirror (mirror l)) (mirror (mirror r))` (found)
    expected type `mirror (mirror (Branch l r)) ≡ ?0 A l r`, but this has type `Branch (mirror (mirror l)) (mirror (mirror r)) ≡ Branch l (mirror (mirror r))`
    here `?0` is the implicit argument {b} of `◌∙◌` (introduced at 9:5)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore shapes.ml
  $ edit shapes.ml 'mirror right' 'mirror t'
  $ check shapes.ml
  shapes.ml:5:1: V302 mirror needs a proof that it ends. In every call to itself, pass on a part of a list or a tree, or make an integer argument, or the difference or sum of two, smaller or larger.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose shapes.ml --run
  [1]
  $ hide shapes.antt
  $ cat > shapes.antt <<'EOF'
  > from vox.Code use tree, mirror
  > from std.Path use ◌≡◌, refl
  > 
  > law_mirror : {A : Type 0} → (t : tree A) → mirror t ≡ t → t ≡ t
  > law_mirror t _ = refl
  > EOF
  $ restore shapes.ml
  $ check shapes.ml
  V301 Vox check failed. law_mirror must conclude an equality mentioning the compiled mirror
  [1]
  $ edit signals.ml 'enabled &&' 'enabled ||'
  $ check signals.ml
  signals.ml:21:56: V302 AnTT could not prove hold_blocks true Stop ≡ true. TypeMismatch: in `check_hold_blocks`: expected type `hold_blocks true Stop ≡ true`, but this has type `hold_blocks true Stop ≡ hold_blocks true Stop` Run vox model signals.ml --goal hold_blocks for the full goal.
  signals.antt:8:24: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_drive`: as printed, the two types differ only where one has `commands` (expected), right after `drive a ((true, true) ∷ commands) ≡ drive a`
    and the other has `((true, true) ∷ commands)` (found)
    computed as far as they go, the two types differ only where one has `a` (expected) and the other has `(vox.Code.next a)` (found)
    expected type `drive a ((true, true) ∷ commands) ≡ drive a commands`, but this has type `drive a ((true, true) ∷ commands) ≡ drive a ((true, true) ∷ commands)`
    `drive a commands` is stuck on `commands`
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose signals.ml --run
  [1]
  $ restore signals.ml
  $ check signals.ml --cases 8
  signals.ml:21:56: V402 hold_blocks needs 6 cases with 5 remaining. Raise --cases or write a proof.
  The proof budget ran out. The result is inconclusive.
  [2]
  $ cat > broken.ml <<'EOF'
  > let f (a : bool) = true [@@vox.chek]
  > EOF
  $ check broken.ml
  broken.ml:1:25: V201 expected one [@@vox.check] without a payload
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > broken.ml <<'EOF'
  > let f a = let b = not a [@@vox.check] in b
  > EOF
  $ check broken.ml
  broken.ml:1:25: V201 put the Vox attribute on a top-level function binding
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > broken.ml <<'EOF'
  > let f = function true -> true
  > EOF
  $ check broken.ml
  broken.ml:1:1: V201 expected an exhaustive function
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > broken.ml <<'EOF'
  > let f x = print_endline x
  > EOF
  $ check broken.ml
  broken.ml:1:11: V201 unsupported callee Stdlib.print_endline in a pure module
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > broken.ml <<'EOF'
  > let not a = a
  > let f a = not a
  > EOF
  $ check broken.ml
  broken.ml:1:1: V201 choose another name for not, because the proof already uses this one
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > broken.ml <<'EOF'
  > let f x = Sys.opaque_identity (not x)
  > EOF
  $ check broken.ml
  broken.ml:1:11: V201 unsupported callee Stdlib.Sys.opaque_identity in a pure module
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > broken.ml <<'EOF'
  > let f x = let r = ref x in !r [@@vox.check]
  > EOF
  $ check broken.ml
  broken.ml:1:31: V201 [@@vox.check] requires a Boolean property
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > broken.ml <<'EOF'
  > let f a = Some (not a) [@@vox.check]
  > EOF
  $ check broken.ml
  broken.ml:1:24: V201 [@@vox.check] requires a Boolean property
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > broken.ml <<'EOF'
  > let bad x = if x then true else None
  > EOF
  $ check broken.ml
  broken.ml:1:33: V202 Error: This variant expression is expected to have type bool
         There is no constructor None within type bool
  [1]
  $ restore signals.mli
  $ edit signals.ml 'a = a [@@vox.check]' 'a = a'
  $ edit signals.ml ' [@@vox.check]' ''
  $ check signals.ml
  Both AnTT kernels checked 3 claims without axioms.
  signals.ml
       3  next (private)  no direct claim
       9  advance (private)  no direct claim
      13  drive  author's law law_drive in signals.antt:6
      19  cycles  property by Vox
      21  hold_blocks  property by Vox
  $ hide signals.antt
  $ check signals.ml
  signals.mli:3:52: V301 the signature requires law_drive in signals.antt
  [1]
  $ restore signals.antt
  $ edit signals.antt ' ≡ drive a' ' ≡ drive (advance true true a)'
  $ edit signals.antt 'aspect, drive' 'aspect, drive, advance'
  $ check signals.ml
  signals.antt:1:34: V302 Scope: module `vox.Code` has no `advance` that can be named from here: it is private to `vox.Code` and the modules below it; to be named from here it wants `pub` where `vox.Code` declares it or brings it in
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore signals.antt
  $ restore signals.ml
  $ edit signals.ml 'a = a [@@vox.check]' 'a = a'
  $ edit signals.ml ' [@@vox.check]' ''
  $ edit signals.ml 'enabled &&' 'enabled ||'
  $ check signals.ml
  signals.mli:5:42: V302 AnTT could not prove hold_blocks true Stop ≡ true. TypeMismatch: in `check_hold_blocks`: expected type `hold_blocks true Stop ≡ true`, but this has type `hold_blocks true Stop ≡ hold_blocks true Stop` Run vox model signals.ml --goal hold_blocks for the full goal.
  signals.antt:8:24: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_drive`: as printed, the two types differ only where one has `commands` (expected), right after `drive a ((true, true) ∷ commands) ≡ drive a`
    and the other has `((true, true) ∷ commands)` (found)
    computed as far as they go, the two types differ only where one has `a` (expected) and the other has `(elim a as (λ x. aspect) [ vox.Code.Stop ↦ vox.Code.Wait | vox.Code.Wait ↦ vox.Code.Go | vox.Code.Go ↦ vox.Code.Stop ])`
    (found)
    expected type `drive a ((true, true) ∷ commands) ≡ drive a commands`, but this has type `drive a ((true, true) ∷ commands) ≡ drive a ((true, true) ∷ commands)`
    `drive a commands` is stuck on `commands`
  The proof is incomplete. A small input may help explain why.
  [1]
  $ restore signals.ml
  $ edit signals.ml 'a = a [@@vox.check]' 'a = a'
  $ edit signals.ml ' [@@vox.check]' ''
  $ edit signals.mli 'cycles : aspect' 'cycles : bool'
  $ check signals.ml
  signals.mli:4:1: V202 Error: The implementation signals.ml
         does not match the interface signals.cmi: 
         Values do not match:
           val cycles : aspect -> bool
         is not included in
           val cycles : bool -> bool
         The type aspect -> bool is not compatible with the type bool -> bool
         Type aspect is not compatible with type bool
         File "signals.mli", line 4, characters 0-39: Expected declaration
         File "signals.ml", line 19, characters 4-10: Actual declaration
  [1]
  $ restore signals.mli
  $ edit signals.mli '[@@vox.law' '[@@vox.laws'
  $ check signals.ml
  signals.mli:3:52: V201 expected [@@vox.check] or [@@vox.law] without a payload
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore signals.mli
  $ edit signals.mli 'cycles : aspect' 'cycles : (aspect [@vox.check])'
  $ check signals.ml
  signals.mli:4:22: V201 put the Vox attribute on a top-level val
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore signals.ml
  $ restore signals.mli
  $ edit signals.ml 'a = a [@@vox.check]' 'a = a
  > 
  > let identity x = x'
  $ edit signals.ml ' [@@vox.check]' ''
  $ edit signals.mli '> aspect -> bool [@@vox.check]
  > ' '> aspect -> bool [@@vox.check]
  > 
  > val identity : bool -> bool
  > '
  $ check signals.ml
  signals.mli:7:1: V201 expected the full implementation type of identity without specialization
  Vox cannot check this construct yet. No proof was issued.
  [1]

A type and a function can have the same name, here and in a library

  $ cat > color.ml <<'EOF'
  > type color = Red | Green
  > let color b = if b then Red else Green
  > let flip = function Red -> Green | Green -> Red
  > let twice b = flip (flip (color b)) = color b [@@vox.check]
  > EOF
  $ cat > color.mli <<'EOF'
  > type color = Red | Green
  > val color : bool -> color
  > val flip : color -> color
  > val twice : bool -> bool [@@vox.check]
  > EOF
  $ cat > flips.ml <<'EOF'
  > let batch xs = Aurox.Parallel.init ~jobs:4 ~grain:2 (Iarray.length xs) (fun i -> Color.flip (Iarray.get xs i))
  > EOF
  $ check flips.ml --using color.ml
  Both AnTT kernels checked 2 claims and 12 scheduler claims without axioms.
  color.ml
       2  color  no direct claim
       3  flip  no direct claim
       4  twice  property by Vox
  flips.ml
       1  batch  safety by Vox
  $ cat > range.ml <<'EOF'
  > type range = { low : int; high : int }
  > let correct (a : int) (b : int) r = r.low <= r.high && (r.low = a || r.low = b)
  > let range a b = { low = a; high = b } [@@vox.ensures correct]
  > EOF
  $ vox diagnose range.ml --run
  range.ml:3:17: V110 range with a = 0, b = -1 fails because the result violates correct(0, -1, { low = 0; high = -1 }). Native test correct returned false. Native call produced { low = 0; high = -1 }.
  [1]

A match can take a tuple apart, and the automatic cases follow it inside

  $ cat > pairs.ml <<'EOF'
  > type level = Low | High
  > let least (p : level * level) = match p with High, High -> High | Low, _ | _, Low -> Low
  > let either_way (p : level * level) = let (a, b) = p in least (a, b) = least (b, a) [@@vox.check]
  > let agree (p : bool option * bool option) =
  >   match p with Some a, Some b -> a = b | None, None -> true | _ -> false
  > let symmetric (p : bool option * bool option) = let (a, b) = p in agree (a, b) = agree (b, a) [@@vox.check]
  > let first (p : bool * bool list) = match p with true, x :: _ -> x | true, [] -> false | false, _ -> true
  > let settled (p : bool * bool list) = first p || not (first p) [@@vox.check]
  > let nested (p : bool * (bool * bool)) = let (a, (b, _)) = p in (a || b) = (b || a) [@@vox.check]
  > let through (f : bool -> bool option) (x : bool) = x || not x || f x = None [@@vox.check]
  > EOF
  $ check pairs.ml
  Both AnTT kernels checked 5 claims without axioms.
  pairs.ml
       2  least  no direct claim
       3  either_way  property by Vox
       4  agree  no direct claim
       6  symmetric  property by Vox
       7  first  no direct claim
       8  settled  property by Vox
       9  nested  property by Vox
      10  through  property by Vox
  through assumes argument 1 is pure, total, deterministic.
