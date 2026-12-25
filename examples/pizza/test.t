Results, options, functions given to functions, and a function inside a function.

  $ . ../test.sh
  $ check pizza.ml
  Both AnTT kernels checked 6 claims without axioms.
  pizza.ml
       7  check_pizzas  safety by Vox
      13  explains  safety by Vox
      22  accept  contract by Vox
      29  minutes  safety by Vox
      34  ready_in_time  property by Vox
      37  accept_all  safety by Vox
  accept ensures explains
  $ run main pizza.ml
  Bake 5 for table 3
  2 too many
  Which table?
  Ready in 30 minutes
  $ cp tests/native.ml native.ml
  $ run native pizza.ml
  220 orders agree

Each of these mistakes has a small example

  $ edit pizza.ml 'if n > most then' 'if n >= most then'
  $ vox diagnose pizza.ml --run
  pizza.ml:23:3: V110 accept with order = { pizzas = 12; table = None } fails because the result violates explains({ pizzas = 12; table = None }, Error (Too_many 0)). Native test explains returned false. Native call produced Error (Too_many 0).
  [1]
  $ restore pizza.ml
  $ edit pizza.ml 'n - most))' 'n))'
  $ vox diagnose pizza.ml --run
  pizza.ml:23:3: V110 accept with order = { pizzas = 13; table = None } fails because the result violates explains({ pizzas = 13; table = None }, Error (Too_many 13)). Native test explains returned false. Native call produced Error (Too_many 13).
  [1]
  $ restore pizza.ml
  $ edit pizza.ml '(n + 3)' '(n + 7)'
  $ vox diagnose pizza.ml --run
  pizza.ml:34:27: V110 ready_in_time with order = { pizzas = 12; table = Some 0 } fails because the checked property returns false. Native call produced false.
  [1]
  $ restore pizza.ml
  $ edit pizza.ml '{ bake; bring_to })' '{ bake = bring_to; bring_to })'
  $ vox diagnose pizza.ml --run
  pizza.ml:23:3: V110 accept with order = { pizzas = 1; table = Some 0 } fails because the result violates explains({ pizzas = 1; table = Some 0 }, Ok { bake = 0; bring_to = 0 }). Native test explains returned false. Native call produced Ok { bake = 0; bring_to = 0 }.
  [1]
  $ restore pizza.ml

Types with parameters hold integers, and one function can work for all of them

  $ cat > pair.ml <<'EOF'
  > type ('a, 'b) both = { left : 'a; right : 'b }
  > type 'a tree = Leaf | Node of 'a * int
  > let swap b = { left = b.right; right = b.left }
  > let total (b : (int, int option) both) =
  >   if 0 <= b.left && b.left <= 100 then
  >     match b.right with Some n when 0 <= n && n <= 100 -> b.left + n | _ -> b.left
  >   else 0
  > let fine b = 0 <= total b && total b <= 200 [@@vox.check]
  > let twice_swapped (b : (int, int option) both) = swap (swap b) = b [@@vox.check]
  > let depth t = match t with Leaf -> 0 | Node (_, n) -> if n < max_int then n + 1 else n
  > EOF
  $ check pair.ml
  Both AnTT kernels checked 5 claims without axioms.
  pair.ml
       3  swap  safety by Vox
       4  total  safety by Vox
       8  fine  property by Vox
       9  twice_swapped  property by Vox
      10  depth  safety by Vox
  $ cat > calls.ml <<'EOF'
  > let limit n = if n > 100 then 100 else n
  > let limited xs = Iarray.map limit xs
  > let largest xs = Iarray.fold_left Int.max 0 xs
  > let next x = let add n = if n < max_int then n + 1 else n in x |> add |> add
  > let grows x = next x >= x [@@vox.check]
  > let shown o = Option.value (Option.map limit o) ~default:0
  > let small o = shown o <= 100 [@@vox.check]
  > let keeps o = Option.is_some (Option.map limit o) = Option.is_some o [@@vox.check]
  > let checked r = Result.value (Result.map limit r) ~default:0 <= 100 [@@vox.check]
  > EOF
  $ check calls.ml
  Both AnTT kernels checked 9 claims without axioms.
  calls.ml
       1  limit  safety by Vox
       2  limited  safety by Vox
       3  largest  safety by Vox
       4  next  safety by Vox
       5  grows  property by Vox
       6  shown  safety by Vox
       7  small  property by Vox
       8  keeps  property by Vox
       9  checked  property by Vox

An operator or a function of String can be an argument

  $ first() { cat > no.ml; vox check no.ml 2>&1 | head -1; }
  $ first <<'EOF'
  > let has xs = Iarray.exists (( = ) 3) xs
  > EOF
  Both AnTT kernels checked 1 claim without axioms.
  $ first <<'EOF'
  > let length name = Option.fold ~none:0 ~some:String.length name
  > EOF
  Both AnTT kernels checked 1 claim without axioms.

A local value of any type, and a pair that nothing uses

  $ cat > any.ml <<'EOF'
  > let toppings (n : int) : int list = let none = [] in let some = n :: none in if n > 0 then some else none
  > let plain (n : int) = n > 0 || toppings n = [] [@@vox.check]
  > let slices (n : int) = let none = None in let _box = (n, true) in let _both = Some (n, none = Some n) in n
  > let same (n : int) = slices n = n [@@vox.check]
  > EOF
  $ vox check any.ml | head -1
  Both AnTT kernels checked 4 claims without axioms.

What is still refused says what to write

  $ refuse() { cat > no.ml; vox check no.ml 2>&1 | head -1; }
  $ refuse <<'EOF'
  > let f a = let same x = x in same a + 1
  > EOF
  no.ml:1:20: V201 write a type here, as in (x : int), because any type fits. An inner function needs one for each parameter
