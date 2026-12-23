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
