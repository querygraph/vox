A type with lists of itself

  $ . ../test.sh
  $ check redact.ml
  Both AnTT kernels checked 2 claims without axioms.
  redact.ml
      11  redact  no direct claim
      16  clean  no direct claim
      21  hidden  property by Vox
      24  once_is_enough  property by Vox
  $ run main redact.ml
  [{"name": 1, "password": null}, {"email": [{"name": 2, "password": null}]}]

Forget the list, or the fields that aren't a password

  $ try() { edit redact.ml "$1" "$2"; vox diagnose redact.ml --run; restore redact.ml; }
  $ try 'List items -> List (List.map redact items)' 'List items -> List items'
  redact.ml:21:1: V110 Redact.hidden (Redact.List [(Redact.Object [(Redact.Password, (Redact.Bool true))])]) returned false. The property requires true.
  $ try 'else key, redact value' 'else key, value'
  redact.ml:21:1: V110 Redact.hidden (Redact.Object [(Redact.Name, (Redact.Object [(Redact.Password, (Redact.Object []))]))]) returned false. The property requires true.

A failed proof names the property and the case

  $ edit redact.ml 'else key, redact value' 'else key, value'
  $ vox check redact.ml
  redact.ml:22:1: V302 AnTT could not prove hidden (Object v₀x₀) ≡ true. TypeMismatch: in `check_hidden`: expected type `hidden (Object v₀x₀) ≡ true`, but this has type `hidden (Object v₀x₀) ≡ hidden (Object v₀x₀)` Run vox model redact.ml --goal hidden for the full goal.
  redact.ml:25:1: V302 AnTT could not prove once_is_enough (Object v₀x₀) ≡ true. TypeMismatch: in `equation₀once_is_enough`: as printed, the two types differ only where one has `right₀once_is_enough` Run vox model redact.ml --goal once_is_enough for the full goal.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose redact.ml --run
  [1]
  $ restore redact.ml

Trees with a list, an option, a tuple or a type of the module around them

  $ cat > trees.ml <<'EOF'
  > type tree = Node of bool * tree list
  > let rec all (Node (b, kids)) = b && List.for_all all kids
  > let rec mirror (Node (b, kids)) = Node (b, List.map mirror kids)
  > let rec flip (Node (b, kids)) = Node (not b, List.map flip kids)
  > let same t = all (mirror t) = all t [@@vox.check]
  > let copy t = mirror t = t [@@vox.check]
  > let twice t = flip (flip t) = t [@@vox.check]
  > type 'a pair = { left : 'a; right : 'a }
  > type chain = End | Link of chain option | Both of chain pair | Named of (bool * chain)
  > let rec ends = function
  >   | End | Link None -> true
  >   | Link (Some c) -> ends c
  >   | Both p -> ends p.left && ends p.right
  >   | Named (_, c) -> ends c
  > let named b = ends (Named (b, Link (Some End))) [@@vox.check]
  > type 'a rose = Rose of 'a * 'a rose list
  > let rec turn (Rose (x, kids)) = Rose (x, List.map turn kids)
  > let root (Rose (x, _)) = x
  > let top (r : bool rose) = root (turn r) = root r [@@vox.check]
  > EOF
  $ check trees.ml
  Both AnTT kernels checked 5 claims without axioms.
  trees.ml
       2  all  no direct claim
       3  mirror  no direct claim
       4  flip  no direct claim
       5  same  property by Vox
       6  copy  property by Vox
       7  twice  property by Vox
      10  ends  no direct claim
      15  named  property by Vox
      17  turn  no direct claim
      18  root  no direct claim
      19  top  property by Vox

A property that is wrong for a tree inside

  $ cat > wrong.ml <<'EOF'
  > type tree = Node of bool * tree list
  > let rec flip (Node (b, kids)) = Node (not b, List.map flip kids)
  > let wrong t = flip t = t [@@vox.check]
  > EOF
  $ vox check wrong.ml
  wrong.ml:3:26: V302 AnTT could not prove wrong (Node false v₀x₁) ≡ true. What is left to show is Node (not false) (right₀wrong.tree.list v₀x₁) ≡ right₀wrong (Node false v₀x₁). Here right₀ is the right side. Run vox model wrong.ml --goal wrong for the full goal.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose wrong.ml --run
  [1]
  $ vox diagnose wrong.ml --run
  wrong.ml:3:1: V110 Wrong.wrong (Wrong.Node (false, [])) returned false. The property requires true.
  [1]

Types that need each other, as statements and expressions do

  $ cat > language.ml <<'EOF'
  > type stmt = Skip | Set of bool | Block of stmt list | If of expr * stmt * stmt
  > and expr = Lit of bool | Not of expr | Do of stmt * expr
  > let rec tidy = function
  >   | Skip -> Skip | Set b -> Set b
  >   | Block l -> Block (List.map tidy l)
  >   | If (e, a, b) -> If (tidy_expr e, tidy a, tidy b)
  > and tidy_expr = function
  >   | Lit b -> Lit b
  >   | Not e -> Not (tidy_expr e)
  >   | Do (s, e) -> Do (tidy s, tidy_expr e)
  > let rec sets = function
  >   | Skip -> true | Set b -> b
  >   | Block l -> List.for_all sets l
  >   | If (e, a, b) -> sets_expr e && sets a && sets b
  > and sets_expr = function
  >   | Lit _ -> true | Not e -> sets_expr e | Do (s, e) -> sets s && sets_expr e
  > let same s = sets (tidy s) = sets s [@@vox.check]
  > let still e = sets_expr (tidy_expr e) = sets_expr e [@@vox.check]
  > let done_ s = tidy s = s [@@vox.check]
  > EOF
  $ check language.ml
  Both AnTT kernels checked 3 claims without axioms.
  language.ml
       3  tidy  no direct claim
       7  tidy_expr  no direct claim
      11  sets  no direct claim
      15  sets_expr  no direct claim
      17  same  property by Vox
      18  still  property by Vox
      19  done_  property by Vox
  $ cat > records.ml <<'EOF'
  > type a = A of b list | End and b = B of a option * bool | C of c and c = { left : a; right : b }
  > let rec fa = function A l -> A (List.map fb l) | End -> End
  > and fb = function B (o, x) -> B (Option.map fa o, not x) | C c -> C (fc c)
  > and fc c = { left = fa c.left; right = fb c.right }
  > let ok x = fa (fa x) = x [@@vox.check]
  > let ok3 c = fc (fc c) = c [@@vox.check]
  > EOF
  $ check records.ml
  Both AnTT kernels checked 2 claims without axioms.
  records.ml
       2  fa  no direct claim
       3  fb  no direct claim
       4  fc  no direct claim
       5  ok  property by Vox
       6  ok3  property by Vox
  $ cat > forest.ml <<'EOF'
  > type 'a tree = Leaf | Node of 'a * 'a forest and 'a forest = Empty | Grow of 'a tree * 'a forest
  > let rec map f = function Leaf -> Leaf | Node (x, k) -> Node (f x, maps f k)
  > and maps f = function Empty -> Empty | Grow (t, k) -> Grow (map f t, maps f k)
  > let p (t : bool tree) = map not (map not t) = t [@@vox.check]
  > EOF
  $ check forest.ml
  Both AnTT kernels checked 1 claim without axioms.
  forest.ml
       2  map  no direct claim
       3  maps  no direct claim
       4  p  property by Vox
  map assumes argument 1 is pure, total, deterministic.
  maps assumes argument 1 is pure, total, deterministic.
  $ cat > wrong_forest.ml <<'EOF'
  > type tree = Leaf | Node of bool * forest
  > and forest = Empty | Grow of tree * forest
  > let rec flip = function Leaf -> Leaf | Node (b, f) -> Node (b, flips f)
  > and flips = function Empty -> Empty | Grow (t, f) -> Grow (flip t, flips f)
  > let unused x = print_string x
  > let wrong t = flip t = Leaf [@@vox.check]
  > [@@@vox.only wrong]
  > EOF
  $ vox diagnose wrong_forest.ml --run
  wrong_forest.ml:6:1: V110 Wrong_forest.wrong (Wrong_forest.Node (false, Wrong_forest.Empty)) returned false. The property requires true.
  [1]

Patterns that look into a smaller part

  $ cat > fold.ml <<'EOF'
  > type expr = Lit of bool | Not of expr | And of expr * expr | Or of expr * expr
  > let rec eval = function Lit b -> b | Not e -> not (eval e) | And (a, b) -> eval a && eval b | Or (a, b) -> eval a || eval b
  > let rec fold = function
  >   | Not (Not e) -> fold e
  >   | Not e -> Not (fold e)
  >   | And (Lit true, e) | And (e, Lit true) -> fold e
  >   | And (Lit false, _) -> Lit false
  >   | And (a, b) -> And (fold a, fold b)
  >   | Or (Lit true, _) -> Lit true
  >   | Or (a, b) -> Or (fold a, fold b)
  >   | Lit b -> Lit b
  > let same e = eval (fold e) = eval e [@@vox.check]
  > EOF
  $ check fold.ml
  Both AnTT kernels checked 1 claim without axioms.
  fold.ml
       2  eval  no direct claim
       3  fold  no direct claim
      12  same  property by Vox
  $ cat > push.ml <<'EOF'
  > type expr = Lit of bool | Not of expr | And of expr * expr | Or of expr * expr
  > let rec eval = function Lit b -> b | Not e -> not (eval e) | And (a, b) -> eval a && eval b | Or (a, b) -> eval a || eval b
  > let rec push yes = function
  >   | Lit b -> Lit (if yes then b else not b)
  >   | Not e -> push (not yes) e
  >   | And (a, b) -> if yes then And (push yes a, push yes b) else Or (push yes a, push yes b)
  >   | Or (a, b) -> if yes then Or (push yes a, push yes b) else And (push yes a, push yes b)
  > let rec plain = function Lit _ -> true | Not _ -> false | And (a, b) | Or (a, b) -> plain a && plain b
  > let no_not yes e = plain (push yes e) [@@vox.check]
  > let same yes e = eval (push yes e) = (if yes then eval e else not (eval e)) [@@vox.check]
  > EOF
  $ check push.ml
  Both AnTT kernels checked 2 claims without axioms.
  push.ml
       2  eval  no direct claim
       3  push  no direct claim
       8  plain  no direct claim
       9  no_not  property by Vox
      10  same  property by Vox
  $ cat > steps.ml <<'EOF'
  > let rec pairs = function a :: b :: rest -> (a && b) && pairs rest | [ a ] -> a | [] -> true
  > let rec all = function [] -> true | a :: rest -> a && all rest
  > let same l = pairs l = all l [@@vox.check]
  > let rec swap = function a :: b :: rest -> b :: a :: swap rest | l -> l
  > let twice (l : bool list) = swap (swap l) = l [@@vox.check]
  > EOF
  $ check steps.ml
  Both AnTT kernels checked 2 claims without axioms.
  steps.ml
       1  pairs  no direct claim
       2  all  no direct claim
       3  same  property by Vox
       4  swap  no direct claim
       5  twice  property by Vox

A case that nothing reaches. OCaml only warns about it.

  $ cat > spare.ml <<'EOF'
  > type expr = Lit of bool | Not of expr
  > let rec eval = function Lit b -> b | Not e -> not (eval e)
  > let rec copy = function Not e -> Not (copy e) | Not (Not e) -> copy e | Lit b -> Lit b
  > let same e = eval (copy e) = eval e [@@vox.check]
  > EOF
  $ check spare.ml
  Both AnTT kernels checked 1 claim without axioms.
  spare.ml
       2  eval  no direct claim
       3  copy  no direct claim
       4  same  property by Vox

Not yet

  $ refuse() { echo "$1" > refused.ml; check refused.ml; }
  $ refuse 'type tree = Node of int * tree list let rec size (Node (_, kids)) = List.fold_left (fun n t -> n + size t) 1 kids'
  refused.ml:1:69: V201 Vox can't do integer arithmetic on tree yet, because tree has a list or another type with itself inside
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ refuse 'type tree = Node of bool * tree iarray let top (Node (b, _)) = b'
  refused.ml:1:28: V201 tree is inside an array here. Vox can only check a type with a list, an option or a tuple of itself
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > refused.ml <<'EOF'
  > type tree = Leaf | Node of int * forest
  > and forest = Empty | Grow of tree * forest
  > let rec size = function Leaf -> 0 | Node (_, f) -> 1 + sizes f
  > and sizes = function Empty -> 0 | Grow (t, f) -> size t + sizes f
  > EOF
  $ check refused.ml
  refused.ml:3:1: V201 Vox can't do integer arithmetic on tree yet, because tree has a list or another type with itself inside
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > refused.ml <<'EOF'
  > type tree = Leaf | Node of bool * forest
  > and forest = Empty | Grow of tree * forest
  > let rec spin = function Leaf -> Leaf | Node (b, f) -> spin (Node (b, f))
  > and spins = function Empty -> Empty | Grow (t, f) -> Grow (spin t, spins f)
  > let p t = spin t = spin t [@@vox.check]
  > EOF
  $ check refused.ml
  refused.ml:3:60: V201 recursive call must use a strict part of the matched argument
  Vox cannot check this construct yet. No proof was issued.
  [1]
