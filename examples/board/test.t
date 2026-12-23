Multiply two numbers that both vary, to find a square on a board of any size.

  $ . ../test.sh
  $ check board.ml
  Both AnTT kernels checked 7 claims without axioms.
  board.ml
       6  fits  safety by Vox
       8  on_board  safety by Vox
      10  position  contract by Vox
      13  stored  safety by Vox
      15  cell  contract by Vox
      18  cell_or  safety by Vox
      22  leads_back  property by Vox
  position requires on_board
  cell requires stored
  $ run main board.ml
  (2, 0) holds x
  (2, 1) holds !
  (3, 0) holds ?
  $ cp tests/native.ml native.ml
  $ run native board.ml
  10816 squares agree

Each of these mistakes has a small example

  $ edit board.ml 'x < size.width' 'x <= size.width'
  $ vox diagnose board.ml --run
  board.ml:15:29: V110 cell with size = { width = 0; height = 1 }, cells = "", x = 0, y = 0 fails because index 0 is outside a string of length 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ restore board.ml
  $ edit board.ml '(y * size.width) + x' '(y * size.height) + x'
  $ vox diagnose board.ml --run
  board.ml:15:29: V110 cell with size = { width = 1; height = 2 }, cells = "..", x = 0, y = 1 fails because index 2 is outside a string of length 2. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ restore board.ml
  $ edit board.ml ' && size.height <= most' ''
  $ vox diagnose board.ml --run
  board.ml:10:27: V110 position with size = { width = 2; height = 2305843009213693953 }, x = 1, y = 2305843009213693952 fails because 2305843009213693952 * 2 wraps to min_int. Native call produced -4611686018427387903.
  [1]
  $ restore board.ml
  $ edit board.ml 'p mod size.width = x' 'p mod size.height = x'
  $ vox diagnose board.ml --run
  board.ml:23:3: V110 leads_back with size = { width = 2; height = 1 }, x = 1, y = 0 fails because the checked property returns false. Native call produced false.
  [1]
  $ restore board.ml

A product is safe between constant bounds, or after a division

  $ cat > area.ml <<'EOF'
  > let small n = -1000 <= n && n <= 1000
  > let product a b = if small a && small b then a * b else 0
  > let bounded a b = -1_000_000 <= product a b && product a b <= 1_000_000 [@@vox.check]
  > let square n = product n n >= 0 [@@vox.check]
  > let either_way a b = product a b = product b a [@@vox.check]
  > let more a b c = if small a && small b && small c && 0 <= c && a <= b then a * c <= b * c else true [@@vox.check]
  > let one_more a b = if small a && small b then a * (b + 1) = (a * b) + a else true [@@vox.check]
  > let sum n = if 0 <= n && n <= 1_000_000 then n * (n + 1) / 2 else 0
  > let area w h = if w < 0 || h <= 0 || w > max_int / h then None else Some (w * h)
  > let rounded n size = if 0 < size && 0 <= n then n / size * size else 0
  > let rounds_down n size = size <= 0 || n < 0 || (rounded n size <= n && n - rounded n size < size) [@@vox.check]
  > EOF
  $ check area.ml
  Both AnTT kernels checked 11 claims without axioms.
  area.ml
       1  small  safety by Vox
       2  product  safety by Vox
       3  bounded  property by Vox
       4  square  property by Vox
       5  either_way  property by Vox
       6  more  property by Vox
       7  one_more  property by Vox
       8  sum  safety by Vox
       9  area  safety by Vox
      10  rounded  safety by Vox
      11  rounds_down  property by Vox
  $ edit area.ml 'w > max_int / h' 'w > max_int / h + 1'
  $ vox diagnose area.ml --run
  area.ml:9:42: V110 area with w = 0, h = 1 fails because max_int + 1 wraps to min_int. Native call produced None.
  [1]
  $ restore area.ml
  $ edit area.ml '&& 0 <= c ' ''
  $ vox diagnose area.ml --run
  area.ml:6:18: V110 more with a = -1, b = 0, c = -1 fails because the checked property returns false. Native call produced false.
  [1]
  $ restore area.ml

A library can multiply for its callers

  $ cat > money.ml <<'EOF'
  > let small n = 0 <= n && n <= 1_000_000
  > let half n = n / 2 [@@vox.requires small]
  > let area w h = if small w && small h then w * h else 0
  > EOF
  $ sed -n 's/^let small.*/val small : int -> bool/p; s/^let half.*/val half : int -> int [@@vox.requires small]/p; s/^let area.*/val area : int -> int -> int/p' money.ml > money.mli
  $ cat > shop.ml <<'EOF'
  > let part n = if Money.small n then Money.half n else 0
  > let never_negative w h = Money.area w h >= 0 [@@vox.check]
  > EOF
  $ check shop.ml --using money.ml
  Both AnTT kernels checked 3 claims without axioms.
  money.ml
       1  small  safety by Vox
       2  half  contract by Vox
       3  area  safety by Vox
  half requires small
  Both AnTT kernels checked 2 claims without axioms.
  shop.ml
       1  part  safety by Vox
       2  never_negative  property by Vox
