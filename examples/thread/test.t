Integer arithmetic on types that contain themselves

  $ . ../test.sh
  $ check thread.ml
  Both AnTT kernels checked 6 claims without axioms.
  thread.ml
       5  fits  safety by Vox
       8  count  contract by Vox
      13  like  safety by Vox
  count ensures fits
  $ run main thread.ml
  5 99+ 1

Start at the wrong number, or forget that a counter can be full

  $ try() { edit thread.ml "$1" "$2"; vox diagnose thread.ml --run; restore thread.ml; }
  $ try '1 comment.replies' '0 comment.replies'
  thread.ml:9:3: V110 count with comment = { likes = 0; replies = [] } fails because the result violates fits({ likes = 0; replies = [] }, 0). Native test fits returned false. Native call produced 0.
  $ try 'if comment.likes < max_int then { comment with likes = comment.likes + 1 } else comment' '{ comment with likes = comment.likes + 1 }'
  thread.ml:14:26: V110 like with comment = { likes = max_int; replies = [] } fails because max_int + 1 wraps to min_int. Native call produced { likes = -4611686018427387904; replies = [] }.

Without a limit the count could be too large, but no thread that fits in memory shows it

  $ edit thread.ml 'min most (n + count reply)' 'n + count reply'
  $ check thread.ml
  thread.ml:9:34: V302 List.fold_left in count needs a proof of a result within min_int and max_int. It would go wrong with kept = max_int, list = [{ likes = 0; replies = [] }] because max_int + 1 wraps to min_int. Vox found no such call, but can't rule it out. Say what stays true with [@@vox.invariant keeps] on count. The function keeps takes the same inputs and then the accumulator.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose thread.ml --run
  [1]
  $ restore thread.ml

An evaluator, where a call has a list of expressions

  $ cat > eval.ml <<'EOF'
  > type expr = Const of int | Add of expr * expr | Sum of expr list
  > let small (_ : expr) n = 0 <= n && n <= 100
  > let small_all (_ : expr list) n = 0 <= n && n <= 100
  > let rec eval = function
  >   | Const n -> max 0 (min n 100)
  >   | Add (a, b) -> min 100 (eval a + eval b)
  >   | Sum items -> sum items
  > [@@vox.ensures small]
  > and sum = function [] -> 0 | e :: rest -> min 100 (eval e + sum rest)
  > [@@vox.ensures small_all]
  > EOF
  $ check eval.ml
  Both AnTT kernels checked 4 claims without axioms.
  eval.ml
       2  small  safety by Vox
       3  small_all  safety by Vox
       4  eval  contract by Vox
       9  sum  contract by Vox
  eval ensures small
  sum ensures small_all

A list of pairs, and two lists in one type

  $ cat > json.ml <<'EOF'
  > type json = Null | Number of int | Array of json list | Object of (string * json) list
  > let small (_ : json) n = 0 <= n && n <= 500
  > let rec weight = function
  >   | Null -> 0
  >   | Number n -> min 9 (max 0 n)
  >   | Array items -> List.fold_left (fun n item -> min 500 (n + weight item)) 0 items
  >   | Object fields -> List.fold_left (fun n (_, item) -> min 500 (n + weight item)) 0 fields
  > [@@vox.ensures small]
  > EOF
  $ check json.ml
  Both AnTT kernels checked 8 claims without axioms.
  json.ml
       2  small  safety by Vox
       3  weight  contract by Vox
  weight ensures small

Two types joined with `and`. A step can also go down two levels at once.

  $ cat > forest.ml <<'EOF'
  > type tree = Leaf | Node of int * forest
  > and forest = Empty | Grow of tree * forest
  > let small (_ : tree) n = 0 <= n && n <= 100
  > let smalls (_ : forest) n = 0 <= n && n < 100
  > let rec depth t = match t with Leaf -> 0 | Node (_, f) -> 1 + depths f
  > [@@vox.ensures small]
  > and depths f = match f with Empty -> 0 | Grow (t, f) -> min 99 (max (depth t) (depths f))
  > [@@vox.ensures smalls]
  > let rec first t = match t with Leaf -> 0 | Node (n, Empty) -> n | Node (_, Grow (t, _)) -> first t
  > let next t = min 5 (max 0 (first t)) + 1
  > EOF
  $ check forest.ml
  Both AnTT kernels checked 6 claims without axioms.
  forest.ml
       3  small  safety by Vox
       4  smalls  safety by Vox
       5  depth  contract by Vox
       7  depths  contract by Vox
       9  first  safety by Vox
      10  next  safety by Vox
  depth ensures small
  depths ensures smalls

The integers in a tree can be anything. A result can also be a tree.

  $ cat > total.ml <<'EOF'
  > type tree = Node of int * tree list
  > let small (_ : tree) n = 0 <= n && n <= 100
  > let small_all (_ : tree list) n = 0 <= n && n <= 100
  > let rec total (Node (n, kids)) = max n (totals kids)
  > [@@vox.ensures small]
  > and totals = function [] -> 0 | t :: rest -> min 100 (total t + totals rest)
  > [@@vox.ensures small_all]
  > EOF
  $ vox diagnose total.ml --run
  total.ml:4:34: V110 total with arg = Node (max_int, []) fails because the result violates small(Node (max_int, []), max_int). Native test small returned false. Native call produced 4611686018427387903.
  [1]
  $ cat > clean.ml <<'EOF'
  > type json = Null | Number of int | Array of json list | Object of (string * json) list
  > let rec clean = function
  >   | Null -> Null
  >   | Number n -> Number (n + 1)
  >   | Array items -> Array (List.map clean items)
  >   | Object fields -> Object (List.map (fun (name, item) -> name, clean item) fields)
  > EOF
  $ vox diagnose clean.ml --run
  clean.ml:4:24: V110 clean with arg = Number max_int fails because max_int + 1 wraps to min_int. Native call produced Number (-4611686018427387904).
  [1]

Constructors with names that AnTT uses. An example has the names of the author.

  $ cat > names.ml <<'EOF'
  > type json = Null | Bool of bool | Int of int | List of json list
  > let small (_ : json) n = 0 <= n && n <= 50
  > let rec weight = function
  >   | Null -> 0
  >   | Bool b -> if b then 1 else 0
  >   | Int n -> min 9 (max 0 n)
  >   | List items -> List.fold_left (fun n j -> min 50 (n + weight j)) 0 items
  > [@@vox.ensures small]
  > EOF
  $ check names.ml
  Both AnTT kernels checked 5 claims without axioms.
  names.ml
       2  small  safety by Vox
       3  weight  contract by Vox
  weight ensures small
  $ edit names.ml 'then 1 else 0' 'then 51 else 0'
  $ vox diagnose names.ml --run
  names.ml:3:1: V110 weight with arg = Bool true fails because the result violates small(Bool true, 51). Native test small returned false. Native call produced 51.
  [1]

Not yet

  $ cat > refused.ml <<'EOF'
  > type tree = Node of int * tree list
  > let next (a : tree) (b : tree) n = if a = b && n < 5 then n + 1 else 0
  > EOF
  $ check refused.ml
  refused.ml:2:39: V201 Vox can't compare values of a type that contains itself next to integer arithmetic yet. Write a recursive function for it
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > refused.ml <<'EOF'
  > type tree = Leaf | Node of int * forest
  > and forest = Empty | Grow of tree * forest
  > let rec walk = function Leaf -> 0 | Node (n, f) -> min 9 (max 0 n + max 0 (walks f))
  > and walks f = match f with Empty -> 0 | Grow (Leaf, f) -> walks f | Grow (Node (n, g), f) -> max (walk (Node (0, g))) (walks f)
  > EOF
  $ check refused.ml
  refused.ml:3:1: V201 walk and walks need each other. Each has to match on an argument first, and pass on a part of it
  Vox cannot check this construct yet. No proof was issued.
  [1]
