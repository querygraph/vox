Records, options, tuples and choices inside each other.

  $ . ../test.sh
  $ check receipt.ml
  Both AnTT kernels checked 7 claims without axioms.
  receipt.ml
       4  sane  safety by Vox
      10  adds_up  safety by Vox
      14  bill  contract by Vox
      24  offer  safety by Vox
      30  keeps  safety by Vox
      34  offer_once  contract by Vox
      37  offer_all  safety by Vox
  bill requires sane ensures adds_up
  offer_once ensures keeps [discount]
  $ run main receipt.ml
  450 becomes 0 and saves 450
  1999 becomes 1000 and saves 999
  300 becomes 0 and saves 300
  $ cp tests/native.ml native.ml
  $ run native receipt.ml
  3854 lines agree

Each of these mistakes has a small example

  $ edit receipt.ml 'if n < price then (price - n, n) else (0, price)' '(price - n, n)'
  $ vox diagnose receipt.ml --run
  receipt.ml:15:3: V110 bill with line = { price = 0; discount = Some (Off 1); gift = false } fails because the result violates adds_up({ price = 0; discount = Some (Off 1); gift = false }, (-1, 1)). Native test adds_up returned false. Native call produced (-1, 1).
  [1]
  $ restore receipt.ml
  $ edit receipt.ml '(price - price / 2, price / 2)' '(price / 2, price / 2)'
  $ vox diagnose receipt.ml --run
  receipt.ml:15:3: V110 bill with line = { price = 1; discount = Some Half; gift = false } fails because the result violates adds_up({ price = 1; discount = Some Half; gift = false }, (0, 0)). Native test adds_up returned false. Native call produced (0, 0).
  [1]
  $ restore receipt.ml
  $ edit receipt.ml 'n >= 0' 'n >= -1'
  $ vox diagnose receipt.ml --run
  receipt.ml:18:24: V110 bill with line = { price = max_int; discount = Some (Off (-1)); gift = false } fails because max_int - (-1) wraps to min_int. Native call produced (-4611686018427387904, -1).
  [1]
  $ restore receipt.ml
  $ edit receipt.ml '{ discount = None; gift = false; _ }' '{ gift = false; _ }'
  $ vox diagnose receipt.ml --run
  receipt.ml:34:32: V110 offer_once with line = { price = 0; discount = Some (Off 0); gift = false }, discount = Half fails because the result violates keeps({ price = 0; discount = Some (Off 0); gift = false }, Half, { price = 0; discount = Some Half; gift = false }). Native test keeps returned false. Native call produced { price = 0; discount = Some Half; gift = false }.
  [1]
  $ restore receipt.ml

A value can have constructors with parts, in arrays and in folds too

  $ cat > shapes.ml <<'EOF'
  > type shape = Dot | Box of int * int | Ring of int option
  > let least s = match s with Dot -> 0 | Box (w, h) -> if w < h then w else h | Ring None -> -1 | Ring (Some r) -> r
  > let largest (shapes : shape iarray) =
  >   Iarray.fold_left (fun best s -> let n = least s in if n > best then n else best) 0 shapes
  > let kinds (shapes : shape iarray) =
  >   Iarray.fold_left (fun (dots, boxes) s ->
  >     match s with Dot -> (true, boxes) | Box _ -> (dots, true) | Ring _ -> (dots, boxes)) (false, false) shapes
  > let turn s = match s with Box (w, h) -> Box (h, w) | Dot | Ring _ -> s
  > let twice s = turn (turn s) = s [@@vox.check]
  > let turned shapes = Iarray.map turn shapes
  > let wide shapes = Iarray.find_opt (fun s -> match s with Ring (Some r) -> r > 3 | _ -> false) shapes
  > let kept (pairs : (int * bool) iarray) = Iarray.map (fun (n, b) -> if b then n else 0) pairs
  > EOF
  $ check shapes.ml
  Both AnTT kernels checked 8 claims without axioms.
  shapes.ml
       2  least  safety by Vox
       3  largest  safety by Vox
       5  kinds  safety by Vox
       8  turn  safety by Vox
       9  twice  property by Vox
      10  turned  safety by Vox
      11  wide  safety by Vox
      12  kept  safety by Vox
  $ edit shapes.ml 'Box (w, h) -> Box (h, w)' 'Box (w, h) -> Box (h, h)'
  $ vox diagnose shapes.ml --run
  shapes.ml:9:15: V110 twice with s = Box (0, -1) fails because the checked property returns false. Native call produced false.
  [1]
  $ restore shapes.ml
  $ cat > sums.ml <<'EOF'
  > type shape = Dot | Box of int * int | Ring of int option
  > let grow s = match s with Box (w, h) -> Box (w + 1, h) | s -> s
  > EOF
  $ vox diagnose sums.ml --run
  sums.ml:2:46: V110 grow with s = Box (max_int, 0) fails because max_int + 1 wraps to min_int. Native call produced Box (-4611686018427387904, 0).
  [1]

Pairs can come in and go out

  $ cat > pairs.ml <<'EOF'
  > let order (a, b) = if (a : int) <= b then (a, b) else (b, a)
  > let sorted _ (a, b) = (a : int) <= b
  > let order' p = order p [@@vox.ensures sorted]
  > let same (a, b) = let c, d = order (a, b) in c = a && d = b || c = b && d = a [@@vox.check]
  > let deep (o : (int option * int) option) = match o with Some (Some a, b) when a > b -> a | Some (_, b) -> b | None -> 0
  > EOF
  $ check pairs.ml
  Both AnTT kernels checked 4 claims without axioms.
  pairs.ml
       1  order  safety by Vox
       2  sorted  safety by Vox
       3  order'  contract by Vox
       4  same  property by Vox
       5  deep  no direct claim
  order' ensures sorted [(int * int)]
  $ edit pairs.ml 'else (b, a)' 'else (b, b)'
  $ vox diagnose pairs.ml --run
  pairs.ml:4:19: V110 same with arg = (0, -1) fails because the checked property returns false. Native call produced false.
  [1]
  $ restore pairs.ml
