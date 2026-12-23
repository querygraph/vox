Modules inside a file

  $ . ../test.sh
  $ check oven.ml
  Both AnTT kernels checked 4 claims without axioms.
  oven.ml
       7  Heat.safe  safety by Vox
       9  Heat.set  contract by Vox
      16  Door.push  no direct claim
      19  ready  no direct claim
      22  fair  safety by Vox
      25  bake  contract by Vox
  Heat.set ensures Heat.safe
  bake ensures fair
  $ run main oven.ml
  Put it in
  8 minutes

A heater without a limit, and one minute too few

  $ edit oven.ml 'max 0 (min hottest degrees)' 'max 0 degrees'
  $ vox diagnose oven.ml --run
  oven.ml:9:21: V110 Heat.set with degrees = 251 fails because the result violates Heat.safe(251, { degrees = 251 }). Native test Heat.safe returned false. Native call produced { degrees = 251 }.
  [1]
  $ restore oven.ml
  $ edit oven.ml '5 <= minutes' '6 <= minutes'
  $ vox diagnose oven.ml --run
  oven.ml:26:3: V110 bake with degrees = 250 fails because the result violates fair(250, 5). Native test fair returned false. Native call produced 5.
  [1]
  $ restore oven.ml

One function, its rule and its approval have the module in front.

  $ vox check oven.ml --only Heat.set --expect 'Oven.Heat.set ensures Heat.safe' | grep 'Heat\|outside'
       7  Heat.safe  safety by Vox
       9  Heat.set  contract by Vox
  Oven selects Heat.set. Checked source includes Heat.safe, Heat.set.
    Door.push at line 16 is outside the proof.
    ready at line 19 is outside the proof.
    fair at line 22 is outside the proof.
    bake at line 25 is outside the proof.
  Heat.set ensures Heat.safe
  Confirmed Oven.Heat.set ensures Heat.safe
  $ vox check oven.ml --review Oven.Heat.set | sed 's/=[0-9a-f]\{64\}/=DIGEST/' | tail -3
    Includes Oven.Heat.safe
    Types Oven.Heat.t
    To require this contract, add --review Oven.Heat.set=DIGEST
  $ vox functions oven.ml
  Heat.safe
  Heat.set
  Door.push
  ready
  fair
  bake
  $ vox model oven.ml --goal Heat.set | tail -2
  proof_Heat·set : Code.Goal_Heat·set
  proof_Heat·set lo₀ hi₀ h₂ h₃ p₀ h₅ h₆ h₇ h₈ = ?

The module changes the names in AnTT and nothing else.

  $ mkdir whole
  $ (printf 'module W = struct '; cat oven.ml; echo end) > whole/oven.ml
  $ vox model oven.ml > plain
  $ (cd whole && vox model oven.ml) | sed 's/W·//g; s/W\.//g' | cmp - plain

Two modules with the same names, `open`, modules inside others, and other names for them

  $ cat > same.ml <<'EOF'
  > module A = struct type t = X | Y  let f = function X -> 1 | Y -> 2  let n = 5 end
  > module B = struct type t = X | Z  let f = function X -> 10 | Z -> 20  let n = 7 end
  > open A
  > let g t = f t + n
  > let h t = B.f t + B.n
  > let k (t : t) = match t with X -> B.X | Y -> B.Z
  > let both t = A.f t + B.(f (k t) + n)
  > EOF
  $ check same.ml
  Both AnTT kernels checked 6 claims without axioms.
  same.ml
       1  A.f  safety by Vox
       2  B.f  safety by Vox
       4  g  safety by Vox
       5  h  safety by Vox
       6  k  safety by Vox
       7  both  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ cat > deep.ml <<'EOF'
  > module I = Int
  > module A = struct
  >   module Deep = struct type t = P | Q  let v = function P -> 1 | Q -> 2 end
  >   module D = Deep
  >   let w (x : D.t) = D.v x
  > end
  > module X = A.D
  > let z (t : X.t) = X.v t + A.w t
  > let m (a : I.t) (b : I.t) = I.compare a b
  > EOF
  $ check deep.ml
  Both AnTT kernels checked 4 claims without axioms.
  deep.ml
       3  A.Deep.v  safety by Vox
       5  A.w  safety by Vox
       8  z  safety by Vox
       9  m  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].

A value from a module, in an example that runs

  $ cat > tree.ml <<'EOF'
  > module T = struct
  >   type tree = Leaf | Node of tree * int * tree
  >   let rec mirror t = match t with Leaf -> Leaf | Node (l, x, r) -> Node (mirror r, x, mirror l)
  >   let up t = match t with Leaf -> Leaf | Node (l, x, r) -> Node (l, x + 1, r)
  >   let low (_ : tree) (r : tree) = match r with Leaf -> true | Node (_, x, _) -> x < 9
  >   let set t n = match t with Leaf -> Node (Leaf, n mod 10, Leaf) | t -> t
  > end
  > let pick (t : T.tree) = match t with T.Leaf -> T.Node (T.Leaf, 9, T.Leaf) | t -> t
  > [@@vox.ensures T.low]
  > EOF
  $ vox diagnose tree.ml --run
  tree.ml:4:69: V110 T.up with t = T.Node (T.Leaf, max_int, T.Leaf) fails because max_int + 1 wraps to min_int. Native call produced T.Node (T.Leaf, -4611686018427387904, T.Leaf).
  [1]

A law about a function in a module. AnTT has another dot in the name.

  $ cat > lamp.ml <<'EOF'
  > module M = struct
  >   type t = A | B
  >   let flip t = match t with A -> B | B -> A
  > end
  > EOF
  $ cat > lamp.antt <<'EOF'
  > from Code use M·t, M·A, M·B, M·flip
  > from std.Path use ◌≡◌, refl
  > law_M·flip : (t : M·t) → M·flip (M·flip t) ≡ t
  > law_M·flip M·A = refl
  > law_M·flip M·B = refl
  > EOF
  $ check lamp.ml
  Both AnTT kernels checked 1 claim without axioms.
  lamp.ml
       3  M·flip  author's law law_M·flip in lamp.antt:3

What Vox refuses

  $ refuse() { echo "$1" > refused.ml; check refused.ml; }
  $ refuse 'module F (X : sig val n : int end) = struct let f x = x / 2 end'
  refused.ml:1:10: V201 write this module out with struct and end
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ refuse 'module A = struct let pos (n : int) = n > 0 let div a n = a / n [@@vox.requires pos] end'
  refused.ml:1:65: V301 A.div requires A.pos. Expected the same arguments and a Boolean answer. A.pos has type int -> bool. This use needs int -> int -> bool.
  [1]
  $ refuse 'module A = struct let f x = if x > 5 then 1 / 0 else x end let g x = x'
  refused.ml:1:43: V110 A.f with x = 6 fails because dividing 1 by zero raises Division_by_zero.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose refused.ml --run
  [1]
