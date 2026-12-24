Counts of a list

  $ . ../test.sh
  $ check box.ml
  Both AnTT kernels checked 11 claims without axioms.
  box.ml
       3  size  safety by Vox
       8  unread  safety by Vox
      13  read_all  safety by Vox
      18  at_most_all  property by Vox
      19  nothing_lost  property by Vox
      20  nothing_left  property by Vox
      22  zero_means_none  property by Vox

A letter that gets lost

  $ edit box.ml '{ letter with unread = false } :: read_all rest' 'if letter.pages > 9 then read_all rest else { letter with unread = false } :: read_all rest'
  $ vox diagnose box.ml --run
  box.ml:19:24: V110 nothing_lost with box = [{ unread = false; pages = max_int }] fails because the checked property returns false. Native call produced false.
  [1]
  $ restore box.ml

These can overflow: a tree can use one part twice, and the others count more than the elements

  $ cat > tree.ml <<'EOF'
  > type tree = Leaf | Node of tree * bool * tree
  > let rec size t = match t with Leaf -> 0 | Node (l, _, r) -> size l + 1 + size r
  > EOF
  $ cat > twice.ml <<'EOF'
  > let rec twice l = match l with [] -> 0 | _ :: rest -> 2 + twice rest
  > EOF
  $ cat > both.ml <<'EOF'
  > let rec both l = match l with [] -> 1 | _ :: rest -> both rest + both rest
  > EOF
  $ cat > start.ml <<'EOF'
  > let rec start n l = match l with [] -> n | _ :: rest -> start (n + 1) rest
  > EOF
  $ for file in tree twice both start; do vox check $file.ml 2>&1 | head -n 1 | cut -c 1-90; done
  tree.ml:2:61: V302 size needs a proof of a result within min_int and max_int. Say what siz
  twice.ml:1:55: V302 twice needs a proof of a result within min_int and max_int. Say what t
  both.ml:1:54: V302 both needs a proof of a result within min_int and max_int. Say what bot
  start.ml:1:63: V110 start with n = max_int, l = [false] fails because max_int + 1 wraps to

With a limit, a tree is fine

  $ cat > tree.ml <<'EOF'
  > type tree = Leaf | Node of tree * bool * tree
  > let limit = 1_000_000
  > let within (_ : tree) n = 0 <= n && n <= limit
  > let rec size t =
  >   match t with
  >   | Leaf -> 0
  >   | Node (left, _, right) ->
  >     let a = size left and b = size right in
  >     if a + b < limit then a + b + 1 else limit
  > [@@vox.ensures within]
  > EOF
  $ check tree.ml
  Both AnTT kernels checked 2 claims without axioms.
  tree.ml
       3  within  safety by Vox
       4  size  contract by Vox
  size ensures within

Two elements at a time, a sum that is written the other way, and List.length twice in a file

  $ cat > more.ml <<'EOF'
  > let rec pairs l = match l with x :: (y :: rest) -> let n = pairs rest in if x = (y : int) then n + 1 else n | _ -> 0
  > let rec count (x : int) = function [] -> 0 | y :: rest -> if x = y then count x rest + 1 else count x rest
  > let rec size l = match l with [] -> 0 | _ :: rest -> 1 + size rest
  > let same (l : int list) = size l = List.length l [@@vox.check]
  > let half (l : int list) = List.length l / 2
  > let long (l : int list) = List.length l > 100
  > EOF
  $ check more.ml
  Both AnTT kernels checked 11 claims without axioms.
  more.ml
       1  pairs  safety by Vox
       2  count  safety by Vox
       3  size  safety by Vox
       4  same  property by Vox
       5  half  safety by Vox
       6  long  safety by Vox

A call for the rest of the list, after another look at it

  $ cat > every.ml <<'EOF'
  > let rec every_other l =
  >   match l with
  >   | [] -> 0
  >   | x :: rest -> (match rest with [] -> every_other rest | _ :: more -> if x > 3 then 1 + every_other more else 0)
  > EOF
  $ check every.ml
  Both AnTT kernels checked 1 claim without axioms.
  every.ml
       1  every_other  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
