Loops and references, read as functions that call themselves.

  $ . ../test.sh
  $ check shelves.ml
  Both AnTT kernels checked 14 claims without axioms.
  shelves.ml
       3  on_shelf  safety by Vox
       5  place  contract by Vox
      14  copies  safety by Vox
      21  newest  no direct claim
      27  paired  safety by Vox
      29  bookends  safety by Vox
  Claims cover assertions on each path they reach under the stated conditions.
  bookends asserts a condition at 32:3.
  place ensures on_shelf
  $ run main shelves.ml
  1949 goes to place 1
  2 copies
  The newest is from 1984
  4 bookends
  $ cp tests/native.ml native.ml
  $ run native shelves.ml
  21844 searches

A search that skips a place, one that never ends, and an index that goes too far

  $ edit shelves.ml 'low := middle + 1' 'low := middle + 2'
  $ check shelves.ml
  shelves.ml:7:3: V302 The loop in place needs a proof of postcondition place_loop_after. It would go wrong with shelf = [: 0; 0; 0; 0 :], book = 0, low = 4, high = 0 because the result violates place_loop_after([: 0; 0; 0; 0 :], 0, 4, 0, 4). Vox found no such call, but can't rule it out. Say what stays true with [@@vox.invariant keeps] on place. The function keeps takes the same inputs, then the index of a for loop, and then each reference that the loop assigns.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose shelves.ml --run
  [1]
  $ restore shelves.ml
  $ edit shelves.ml 'low := middle + 1' 'low := middle'
  $ check shelves.ml
  shelves.ml:7:3: V302 The loop in place needs a proof that it ends. In every round, make an integer, or the difference or sum of two, smaller or larger.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose shelves.ml --run
  [1]
  $ restore shelves.ml
  $ edit shelves.ml 'shelf - 1 do' 'shelf do'
  $ check shelves.ml
  shelves.ml:17:8: V110 copies with shelf = [: :], book = 0 fails because index 0 is outside an array of length 0.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose shelves.ml --run
  [1]
  $ restore shelves.ml

Vox finds simple rules for loops and inner functions by itself.

  $ cat > found.ml <<'EOF'
  > let sum_small (l : int list) =
  >   let r = ref 0 in
  >   List.iter (fun x -> if 0 < x && x < 10 && !r < 1000 then r := !r + x) l;
  >   !r
  > let count (x : int) =
  >   let r = ref 0 in
  >   for i = 0 to 9 do if i > x then r := !r + 1 done;
  >   !r
  > let f l = List.fold_left (fun a (x : int) -> if a < 50 then a + 1 else 0) 0 l * 3
  > let g (n : int) =
  >   let rec go (i : int) (a : int) = if i <= 0 then a else go (i - 1) (if a > 5 then 0 else a + 1) in
  >   100 / (go n 0 + 1)
  > let search (shelf : int iarray) (book : int) =
  >   let low = ref 0 and high = ref (Iarray.length shelf) in
  >   while !low < !high do
  >     let middle = !low + (!high - !low) / 2 in
  >     if Iarray.get shelf middle < book then low := middle + 1 else high := middle
  >   done;
  >   !low
  > let two (a : int iarray) (b : int iarray) =
  >   let i = ref 0 and j = ref 0 and n = ref 0 in
  >   while !i < Iarray.length a && !j < Iarray.length b do
  >     if Iarray.get a !i < Iarray.get b !j then incr i
  >     else if Iarray.get a !i > Iarray.get b !j then incr j
  >     else begin incr i; incr j; incr n end
  >   done;
  >   !n
  > let average l =
  >   let sum = List.fold_left (fun a x -> if 0 <= x && x < 1000 && a < 1000000 then a + x else a) 0 l in
  >   match List.length l with 0 -> 0 | n -> sum / n
  > let index_of (a : int iarray) x =
  >   let found = ref (-1) in
  >   for i = 0 to Iarray.length a - 1 do if !found < 0 && Iarray.get a i = x then found := i done;
  >   if !found >= 0 then Iarray.get a !found else 0
  > let gcd a b =
  >   let rec go a b = if b = 0 then a else go b (a mod b) in
  >   if a >= 0 && b >= 0 then go a b else 0
  > let fib n =
  >   let rec go i a b = if i <= 0 then a else go (i - 1) b (if a < 1000000 && b < 1000000 then a + b else b) in
  >   go n 0 1
  > let fair (_ : int list) total = 0 <= total && total <= 1000
  > let bill items = List.fold_left (fun total x -> if 0 <= x && x <= 1000 - total then total + x else total) 0 items
  > [@@vox.ensures fair]
  > EOF
  $ check found.ml
  Both AnTT kernels checked 46 claims without axioms.
  found.ml
       1  sum_small  safety by Vox
       5  count  safety by Vox
       9  f  safety by Vox
      10  g  safety by Vox
      13  search  safety by Vox
      20  two  safety by Vox
      28  average  safety by Vox
      31  index_of  safety by Vox
      35  gcd  safety by Vox
      38  fib  safety by Vox
      41  fair  safety by Vox
      42  bill  contract by Vox
  bill ensures fair

The same works with a library.

  $ cat > price.ml <<'EOF'
  > let small (_ : int) r = 0 <= r && r <= 100
  > let clip x = if x < 0 then 0 else if x > 100 then 100 else x
  > [@@vox.ensures small]
  > EOF
  $ cat > price.mli <<'EOF'
  > val small : int -> int -> bool
  > val clip : int -> int [@@vox.ensures small]
  > EOF
  $ cat > till.ml <<'EOF'
  > let total (a : int iarray) =
  >   let sum = ref 0 in
  >   for i = 0 to Iarray.length a - 1 do
  >     if !sum < 1000 then sum := !sum + Price.clip (Iarray.get a i)
  >   done;
  >   !sum
  > let common (a : int iarray) (b : int iarray) =
  >   let i = ref 0 and j = ref 0 and n = ref 0 in
  >   while !i < Iarray.length a && !j < Iarray.length b do
  >     let x = Price.clip (Iarray.get a !i) and y = Price.clip (Iarray.get b !j) in
  >     if x < y then incr i else if x > y then incr j
  >     else begin incr i; incr j; if !n < 50 then incr n end
  >   done;
  >   !n
  > EOF
  $ cat >> till.ml <<'EOF'
  > let small_n n = n <= 1000
  > let rec climb n = if n <= 0 then 0 else if Price.clip n > 50 then climb (n - 1) else climb (n - 2)
  > [@@vox.requires small_n]
  > EOF
  $ check till.ml --using price.ml
  Both AnTT kernels checked 3 claims without axioms.
  price.ml
       1  small  safety by Vox
       2  clip  contract by Vox, rule for callers by Vox
  clip ensures small
  Both AnTT kernels checked 6 claims without axioms.
  till.ml
       1  total  safety by Vox
       7  common  safety by Vox
      15  small_n  safety by Vox
      16  climb  contract by Vox
  Relies on the rules of Price.clip. Each library has its own proof.
  climb requires small_n

A loop knows the tests, ranges and definitions around it. Six loops in a row are six functions.

  $ cat > nested.ml <<'EOF'
  > let around (x : int) (a : int iarray) =
  >   if x < 0 || x > 100 then 0 else begin
  >     let n = x + 4 in
  >     let low = n - 2 in
  >     let r = ref 0 in
  >     for i = low to n - 1 do
  >       for j = i downto low do if 10 / (n - j) > 5 then r := j done
  >     done;
  >     let last = Iarray.length a - 1 in
  >     for i = 0 to last do for j = i to last do if Iarray.get a i > Iarray.get a j then r := i done done;
  >     !r
  >   end
  > let seats rows row_length =
  >   let last = ref 0 in
  >   if 0 < rows && rows < 100 && 0 < row_length && row_length < 100 then
  >     for row = 0 to rows - 1 do
  >       for seat = 0 to row_length - 1 do last := row * 100 + seat done
  >     done;
  >   !last
  > let many (x : int) =
  >   let r = ref 0 in
  >   for i = 0 to 9 do if i > x then r := i done;
  >   for i = 0 to 9 do if i > x then r := i done;
  >   for i = 0 to 9 do if i > x then r := i done;
  >   for i = 0 to 9 do if i > x then r := i done;
  >   for i = 0 to 9 do if i > x then r := i done;
  >   for i = 0 to 9 do if i > x then r := i done;
  >   !r
  > EOF
  $ check nested.ml
  Both AnTT kernels checked 27 claims without axioms.
  nested.ml
       1  around  safety by Vox
      13  seats  safety by Vox
      20  many  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].

More loops

  $ cat > more.ml <<'EOF'
  > let gcd a b =
  >   let x = ref (if a < 0 then 0 else a) in
  >   let y = ref (if b < 0 then 0 else b) in
  >   while !y > 0 do
  >     let r = !x mod !y in
  >     x := !y;
  >     y := r
  >   done;
  >   !x
  > type tally = { yes : int; no : int }
  > let count (votes : bool iarray) =
  >   let t = ref { yes = 0; no = 0 } in
  >   for i = 0 to Iarray.length votes - 1 do
  >     let now = !t in
  >     if now.yes < 1000 && now.no < 1000 then
  >       t := if Iarray.get votes i then { now with yes = now.yes + 1 } else { now with no = now.no + 1 }
  >   done;
  >   !t
  > let first_over (a : int iarray) limit =
  >   let found = ref None in
  >   let i = ref 0 in
  >   while !i < Iarray.length a && !found = None do
  >     if Iarray.get a !i > limit then found := Some !i;
  >     incr i
  >   done;
  >   !found
  > EOF
  $ check more.ml
  Both AnTT kernels checked 8 claims without axioms.
  more.ml
       1  gcd  safety by Vox
      11  count  safety by Vox
      19  first_over  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].

  $ cat > iterate.ml <<'EOF'
  > let total (l : int list) =
  >   let t = ref 0 in
  >   List.iter (fun x -> if x > 0 && x < 100 && !t < 1000 then t := !t + x) l;
  >   !t
  > let maximum (a : int iarray) = let m = ref min_int in Iarray.iter (fun x -> if x > !m then m := x) a; !m
  > let place (a : bool iarray) = let r = ref (-1) in Iarray.iteri (fun i b -> if b then r := i) a; !r
  > let letters s = let n = ref 0 in String.iter (fun c -> if c = 'a' && !n < 100 then incr n) s; !n
  > let both (a : int iarray) (l : (int * int) list) = let c = ref false in List.iter (fun (x, y) -> Iarray.iter (fun z -> if z = x || z = y then c := true) a) l; !c
  > EOF
  $ check iterate.ml
  Both AnTT kernels checked 15 claims without axioms.
  iterate.ml
       1  total  safety by Vox
       5  maximum  safety by Vox
       6  place  safety by Vox
       7  letters  safety by Vox
       8  both  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].

What goes wrong inside a loop

  $ try() { echo "$1" > tried.ml; vox diagnose tried.ml --run; }
  $ try 'let f n = let t = ref 0 in for i = 0 to n do if i = 3 then failwith "three"; t := i done; !t'
  tried.ml:1:60: V110 f with n = 3 fails because it raises Failure. Native call produced Failure.
  [1]
  $ try 'let f n = let t = ref 0 in for i = 0 to n do assert (!t < 5); t := i done; !t'
  tried.ml:1:46: V110 f with n = 6 fails because the assertion is false. Native call produced Assert_failure.
  [1]
  $ try 'let f x = if x < 0 then invalid_arg "negative"; x'
  tried.ml:1:25: V110 f with x = -1 fails because it raises Invalid_argument. Native call produced Invalid_argument "negative".
  [1]
  $ try 'let f n = let x = ref n in while !x > 0 do () done; !x'
  tried.ml:1:28: V302 The loop in f needs a proof that it ends. In every round, make an integer, or the difference or sum of two, smaller or larger.
  [1]
  $ try 'let sum n = let t = ref 0 in for i = 1 to n do t := !t + i done; !t'
  tried.ml:1:53: V302 The loop in sum needs a proof of a result within min_int and max_int. It would go wrong with n = max_int, i = max_int, t = 1 because 1 + max_int wraps to min_int. Vox found no such call, but can't rule it out. Say what stays true with [@@vox.invariant keeps] on sum. The function keeps takes the same inputs, then the index of a for loop, and then each reference that the loop assigns.
  [1]
  $ try 'let f n = let r = ref 0 in let y = (r := n; 2) in y + !r'
  tried.ml:1:36: V201 assign to a reference in a statement of its own, and not on the way to a value
  [1]
  $ try 'let f n = let r = ref 0 in let rec go i = if i <= 0 then 0 else (r := i; go (i - 1)) in go n + !r'
  tried.ml:1:66: V201 assign to r only in the function that makes it, and not in one inside it
  [1]
  $ try 'let f (r : int ref) = !r'
  tried.ml:1:8: V201 unsupported type Stdlib.ref in a pure module
  [1]
  $ try 'let f n = let r = ref n in let s = r in s := 1; !r'
  tried.ml:1:36: V201 unsupported type Stdlib.ref in a pure module
  [1]
