Loops and references, read as functions that call themselves.

  $ . ../test.sh
  $ check shelves.ml
  Both AnTT kernels checked 10 claims without axioms.
  shelves.ml
       4  between  safety by Vox
       5  on_shelf  safety by Vox
       7  place  contract by Vox
      16  counting  safety by Vox
      18  copies  safety by Vox
      26  newest  no direct claim
  place ensures on_shelf
  $ run main shelves.ml
  1949 goes to place 1
  2 copies
  The newest is from 1984
  $ cp tests/native.ml native.ml
  $ run native shelves.ml
  21844 searches

A search that skips a place, one that never ends, and an index that goes too far

  $ edit shelves.ml 'else high := middle' 'else high := middle - 1'
  $ check shelves.ml
  shelves.ml:9:3: V110 place with shelf = [: 0 :], book = 0 fails because the invariant is false before a round with shelf = [: 0 :], book = 0, low = 0, high = -1.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose shelves.ml --run
  [1]
  $ restore shelves.ml
  $ edit shelves.ml 'low := middle + 1' 'low := middle'
  $ check shelves.ml
  shelves.ml:9:3: V302 The loop in place needs a proof that it ends. In every round, make an integer, or the difference or sum of two, smaller or larger.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose shelves.ml --run
  [1]
  $ restore shelves.ml
  $ edit shelves.ml 'shelf - 1 do' 'shelf do'
  $ check shelves.ml
  shelves.ml:21:8: V110 copies with shelf = [: :], book = 0 fails because index 0 is outside an array of length 0.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose shelves.ml --run
  [1]
  $ restore shelves.ml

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
