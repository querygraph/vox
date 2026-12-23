The functions of List, and functions that call themselves inside another one.

  $ . ../test.sh
  $ check basket.ml
  Both AnTT kernels checked 14 claims without axioms.
  basket.ml
       5  on_shelf  safety by Vox
       6  only_stock  safety by Vox
       8  available  contract by Vox
      13  fair  safety by Vox
      15  bill  contract by Vox
      21  names  safety by Vox
      22  average  safety by Vox
  available ensures only_stock
  bill ensures fair
  $ run main basket.ml
  bread
  olives
  900 cents
  $ cp tests/native.ml native.ml
  $ run native basket.ml
  41371 baskets

A wrong test, a bill without a limit, and a limit that a bill can reach

  $ edit basket.ml 'List.filter on_shelf' 'List.filter (fun item -> item.stock >= 0)'
  $ vox diagnose basket.ml --run
  basket.ml:8:23: V110 available with items = [{ name = ""; cents = 0; stock = 0 }] fails because the result violates only_stock([{ name = ""; cents = 0; stock = 0 }], [{ name = ""; cents = 0; stock = 0 }]). Native test only_stock returned false. Native call produced [{ name = ""; cents = 0; stock = 0 }].
  [1]
  $ restore basket.ml
  $ edit basket.ml ' && item.cents <= limit - total' ''
  $ vox diagnose basket.ml --run
  basket.ml:17:48: V110 bill with items = [{ name = ""; cents = 1; stock = 0 }; { name = ""; cents = max_int; stock = 0 }] fails because 1 + max_int wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ restore basket.ml
  $ edit basket.ml '0 <= total && total <= limit' '0 <= total && total < limit'
  $ vox diagnose basket.ml --run
  basket.ml:16:3: V110 bill with items = [{ name = ""; cents = 999999; stock = 0 }; { name = ""; cents = 1; stock = 0 }] fails because the result violates fair([{ name = ""; cents = 999999; stock = 0 }; { name = ""; cents = 1; stock = 0 }], 1000000). Native test fair returned false. Native call produced 1000000.
  [1]
  $ restore basket.ml

Rules about a filter, a search and a map

  $ cat > orders.ml <<'EOF'
  > type order = { id : int; amount : int }
  > let positive l = List.for_all (fun o -> o.amount > 0) l
  > let result (_ : order list) r = positive r
  > let valid l = List.filter (fun o -> o.amount > 0) l [@@vox.ensures result]
  > let without (id : int) (_ : order list) r = not (List.exists (fun o -> o.id = id) r)
  > let cancel id l = l |> List.filter (fun o -> o.id <> id) [@@vox.ensures without]
  > let found id l r = match r with Some o -> o.id = id | None -> not (List.exists (fun o -> o.id = id) l)
  > let find (id : int) l = List.find_opt (fun o -> o.id = id) l [@@vox.ensures found]
  > let capped l = List.for_all (fun x -> x <= 1000) l
  > let small (_ : int list) r = capped r
  > let clamp l = List.map (fun x -> if x > 1000 then 1000 else x) l [@@vox.ensures small]
  > let both a b = List.append (clamp a) (List.rev (clamp b))
  > EOF
  $ check orders.ml
  Both AnTT kernels checked 17 claims without axioms.
  orders.ml
       2  positive  safety by Vox
       3  result  safety by Vox
       4  valid  contract by Vox
       5  without  safety by Vox
       6  cancel  contract by Vox
       7  found  safety by Vox
       8  find  contract by Vox
       9  capped  safety by Vox
      10  small  safety by Vox
      11  clamp  contract by Vox
      12  both  safety by Vox
  valid ensures result
  cancel ensures without
  find ensures found
  clamp ensures small

What a caller knows about the length and about an element that was found

  $ cat > length.ml <<'EOF'
  > let long l = List.length l > 3
  > let some l = List.length l >= 0 [@@vox.check]
  > let k (l : int list) = match List.find_opt (fun x -> x > 5) l with Some x -> x - 5 | None -> 0
  > let over (max : int) l = match List.find_opt (fun x -> x > max) l with Some x -> x > max | None -> true [@@vox.check]
  > let length l = List.length l
  > let count p l = List.length (List.filter (fun x -> x > (p : int)) l)
  > let mean l = let n = List.length l in if n = 0 then 0 else List.fold_left (fun a x -> if x < 0 || a < 0 || a > 1000 || x > 1000 then a else a + x) 0 l / n
  > EOF
  $ check length.ml
  Both AnTT kernels checked 23 claims without axioms.
  length.ml
       1  long  safety by Vox
       2  some  property by Vox
       3  k  safety by Vox
       4  over  property by Vox
       5  length  safety by Vox
       6  count  safety by Vox
       7  mean  safety by Vox

Text, tuples, enumerations and pipelines

  $ cat > shop.ml <<'EOF'
  > type kind = Food | Toy
  > type item = { kind : kind; price : int; name : string }
  > let cheap max items = List.filter (fun i -> i.price <= max) items
  > let names items = List.map (fun i -> i.name) items
  > let toys items = List.exists (fun i -> match i.kind with Toy -> true | Food -> false) items
  > let kinds items = List.mem Toy (List.map (fun i -> i.kind) items)
  > let has (x : int) l = List.mem x l
  > let firsts (l : (int * bool) list) = List.filter_map (fun (n, ok) -> if ok then Some n else None) l
  > let glue a b c = a @ b @ c
  > let flip l = List.rev l
  > let pairs a l = List.map (fun x -> (a, x)) l
  > EOF
  $ check shop.ml
  Both AnTT kernels checked 2 claims without axioms.
  shop.ml
       3  cheap  no direct claim
       4  names  safety by Vox
       5  toys  no direct claim
       6  kinds  no direct claim
       7  has  no direct claim
       8  firsts  no direct claim
       9  glue  no direct claim
      10  flip  no direct claim
      11  pairs  no direct claim
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].

Functions that call themselves inside another one

  $ cat > inside.ml <<'EOF'
  > let count_up n =
  >   let rec go i acc = if i >= n then List.rev acc else go (i + 1) (i :: acc) in
  >   go 0 []
  > let nested n m =
  >   let rec outer i = if i >= n then 0 else
  >     let rec inner j = if j >= m then i else inner (j + 1) in
  >     let r = inner 0 in if r < 0 then r else outer (i + 1) in
  >   outer 0
  > let map2 (f : int -> int) l = let rec go l = match l with [] -> [] | x :: r -> f x :: go r in go l
  > EOF
  $ check inside.ml
  Both AnTT kernels checked 7 claims without axioms.
  inside.ml
       1  count_up  safety by Vox
       4  nested  safety by Vox
       9  map2  no direct claim
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  map2 assumes argument 1 is pure, total, deterministic.
  $ cat > mixed.ml <<'EOF'
  > let f l =
  >   let double x = if x < 1000 && x > -1000 then x * 2 else x in
  >   let rec go = function [] -> [] | x :: rest when x > 0 -> double x :: go rest | _ :: rest -> go rest in
  >   List.map double (go l)
  > let g l = List.fold_left (fun a (x, b) -> if b then max a x else a) 0 l
  > let h xs = List.for_all (fun x -> List.exists (fun y -> x = (y : int)) xs) xs
  > let k (l : int list) = match List.find_opt (fun x -> x > 5) l with Some x -> x - 5 | None -> 0
  > EOF
  $ check mixed.ml
  Both AnTT kernels checked 6 claims without axioms.
  mixed.ml
       1  f  safety by Vox
       5  g  no direct claim
       6  h  no direct claim
       7  k  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].

More of List, and bits

  $ cat > more.ml <<'EOF'
  > let nth l n = if n < 0 then None else List.nth_opt (l : int list) n
  > let sum l = List.fold_right (fun x a -> if a < 100 && x > 0 && x < 9 then a + x else a) l 0
  > let part l = List.partition (fun x -> x > 0) l
  > let mi l = List.mapi (fun i x -> if x > i then x else i) l
  > let find (l : (int * string) list) k = List.assoc_opt k l
  > let same a b = compare a (b : int) = 0
  > let low n = let r = n land 7 in 0 <= r && r < 8 [@@vox.check]
  > let halved n = if n > 0 then n asr 1 < n else true [@@vox.check]
  > let back n = n / (-2)
  > EOF
  $ check more.ml
  Both AnTT kernels checked 12 claims without axioms.
  more.ml
       1  nth  safety by Vox
       2  sum  safety by Vox
       3  part  no direct claim
       4  mi  safety by Vox
       5  find  safety by Vox
       6  same  safety by Vox
       7  low  property by Vox
       8  halved  property by Vox
       9  back  safety by Vox

What is known around a function of List

A callback can use the tests around it and the rule of its function.

  $ cat > around.ml <<'EOF'
  > let scale n l = if n > 0 then List.map (fun x -> x / n) l else l
  > let half n l =
  >   if n > 0 then (match List.find_opt (fun x -> x / n = 2) l with Some x -> 100 / (x / n) | None -> 0) else 0
  > let positive n (_ : int list) = n > 0
  > let parts n l = List.map (fun x -> x / n) l
  > [@@vox.requires positive]
  > let below n l = if 0 < n && n < 50 then List.filter (fun x -> 0 <= x && x < 50 && x * n < 99) l else []
  > EOF
  $ check around.ml
  Both AnTT kernels checked 14 claims without axioms.
  around.ml
       1  scale  safety by Vox
       2  half  safety by Vox
       4  positive  safety by Vox
       5  parts  contract by Vox
       7  below  safety by Vox
  parts requires positive

What a fold and an inner function need, Vox can find by itself

  $ cat > alone.ml <<'EOF'
  > let total l = List.fold_left (fun a x -> if x < 0 || x > 1000 - a then a else a + x) 0 l
  > let down n = let rec go i = if i = 0 then 0 else go (i - 1) in if n < 0 then 0 else go n
  > EOF
  $ check alone.ml
  Both AnTT kernels checked 8 claims without axioms.
  alone.ml
       1  total  safety by Vox
       2  down  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].

A total that only gets too large when an element comes back

  $ cat > often.ml <<'EOF'
  > let small (_ : int list) r = r < 10
  > let threes l = List.fold_left (fun a x -> if x = 3 && a < 50 then a + 4 else a) 0 l
  > [@@vox.ensures small]
  > EOF
  $ vox diagnose often.ml --run
  often.ml:2:16: V110 threes with l = [3; 3; 3] fails because the result violates small([3; 3; 3], 12). Native test small returned false. Native call produced 12.
  [1]

What Vox refuses

  $ refuse() { echo "$1" > refused.ml; check refused.ml; }
  $ refuse 'let sum l = List.fold_left (+) 0 l'
  refused.ml:1:28: V110 sum with l = [1; max_int] fails because 1 + max_int wraps to min_int.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose refused.ml --run
  [1]
  $ refuse 'let digits n = let rec go n count = if n < 10 then count else go (n / 10) (count + 1) in if n < 0 then 0 else go n 1'
  refused.ml:1:75: V302 go in digits needs a proof of a result within min_int and max_int. It would go wrong with n = 19, count = max_int because max_int + 1 wraps to min_int. Vox found no such call, but can't rule it out. Move the function to the top level, and say what it accepts with [@@vox.requires].
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose refused.ml --run
  [1]
  $ refuse 'let sorted (l : int list) = List.sort compare l'
  refused.ml:1:29: V201 unsupported callee Stdlib.List.sort in a pure module
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ refuse 'let f l = List.map (List.mem 3) l'
  refused.ml:1:20: V202 Error: This value is local but is expected to be global.
  Hint: This is a partial application
        Adding 1 more argument will make the value non-local
  [1]
  $ refuse 'let both n = let rec even n = n = 0 || odd (n - 1) and odd n = n > 0 && even (n - 1) in even n'
  refused.ml:1:44: V110 both with n = min_int fails because min_int - 1 wraps to max_int.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose refused.ml --run
  [1]
  $ refuse 'let third l = List.nth_opt (l : int list) (List.length l - 3)'
  refused.ml:1:15: V110 third with l = [] fails because it raises Invalid_argument.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose refused.ml --run
  [1]
  $ refuse 'let half n = n / (-1)'
  refused.ml:1:14: V110 half with n = min_int fails because -(min_int) wraps to min_int.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose refused.ml --run
  [1]
  $ refuse 'let scale n l = if n >= 0 then List.map (fun x -> x / n) l else l'
  refused.ml:1:51: V110 scale with n = 0, l = [0] fails because dividing 0 by zero raises Division_by_zero.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose refused.ml --run
  [1]
  $ refuse 'type tree = Node of bool * tree list let top (Node (b, _)) = b'
  refused.ml:1:28: V201 tree is inside another type here. Vox can only check a type that contains itself directly, as in Node of tree * tree
  Vox cannot check this construct yet. No proof was issued.
  [1]

The parts of a pair

  $ cat > pairs.ml <<'EOF'
  > let first (p : int * bool) = if snd p then fst p else 0
  > let firsts l = List.map fst l
  > let right l = List.for_all (fun (a, _) -> a >= 0) l
  > let swap p = (snd p, Pair.fst p)
  > let ok (_ : int) (p : int * int) = fst p <= snd p
  > let order n = if n < 5 then (n, 5) else (5, n)
  > [@@vox.ensures ok]
  > let gap n = let p = order n in if fst p < 0 then 0 else snd p - fst p
  > let most l = List.fold_left (fun a p -> max a (fst p)) 0 l
  > let last (t : int * (int * int)) = snd (snd t) / 2
  > EOF
  $ check pairs.ml
  Both AnTT kernels checked 4 claims without axioms.
  pairs.ml
       1  first  no direct claim
       2  firsts  no direct claim
       3  right  no direct claim
       4  swap  no direct claim
       5  ok  safety by Vox
       6  order  contract by Vox
       8  gap  safety by Vox
       9  most  no direct claim
      10  last  safety by Vox
  order ensures ok
  $ refuse 'let bad (p : int * int) = 10 / snd p'
  refused.ml:1:27: V110 bad with p = (0, 0) fails because dividing 10 by zero raises Division_by_zero.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose refused.ml --run
  [1]
