Measure constant factors and preserve the original failing operation.

  $ . ../test.sh
  $ edit rgb.ml '* pixel + 2' '* pixel + 1'
  $ vox diagnose rgb.ml --run
  rgb.ml:9:3: V110 blue with pixel = 0 fails because the result violates blue_at(0, Some 1). Native test blue_at returned false. Native call produced Some 1.
  [1]
  $ cat > bad.ml <<'EOF'
  > let bad pool ~jobs ~grain pixels =
  >   Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length pixels)
  >     (fun i -> 3 * Iarray.get pixels i)
  > EOF
  $ vox diagnose bad.ml --run
  bad.ml:3:15: V110 bad with ~jobs:2 ~grain:1, pixels = [: -2305843009213693953 :], callback position 0 fails because 3 * (-2305843009213693953) wraps to 2305843009213693949. Native call produced 2305843009213693949.
  [1]
  $ cat > discard.ml <<'EOF'
  > let f x = 0 * (x + 1)
  > EOF
  $ vox diagnose discard.ml --run
  discard.ml:1:15: V110 f with x = max_int fails because max_int + 1 wraps to min_int. Native call produced 0.
  [1]
  $ cat > variable.ml <<'EOF'
  > let square x = x * x
  > EOF
  $ check variable.ml
  variable.ml:1:16: V110 square with x = 4611686018427387902 fails because 4611686018427387902 * 4611686018427387902 wraps to 4.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose variable.ml --run
  [1]
  $ cat > scales.ml <<'EOF'
  > let small x = -10 <= x && x <= 10
  > let pos x = if small x then x * 257 else 0
  > let neg x = if small x then (-257) * x else 0
  > let cancel x = not (small x) || pos x + neg x = 0 [@@vox.check]
  > let stride x = if small x then x * 1024 else 0
  > EOF
  $ check scales.ml
  Both AnTT kernels checked 5 claims without axioms.
  scales.ml
       1  small  safety by Vox
       2  pos  safety by Vox
       3  neg  safety by Vox
       4  cancel  property by Vox
       5  stride  safety by Vox
  $ restore rgb.ml
  $ check rgb.ml
  Both AnTT kernels checked 7 claims and 24 scheduler claims without axioms.
  rgb.ml
       1  within  safety by Vox
       3  blue_at  safety by Vox
       8  blue  contract by Vox
      11  channel  safety by Vox
      18  exact  property by Vox
      20  gather  safety by Vox
      24  audit  property by Vox
  gather checks ~jobs then ~grain and rejects nonpositive values.
  gather requires pool on its owning coordinator inside with_pool with no other active batch.
  audit checks ~jobs then ~grain and rejects nonpositive values.
  audit requires pool on its owning coordinator inside with_pool with no other active batch.
  blue ensures blue_at
  $ run main rgb.ml
  104 80 - - 80
  $ cp tests/native.ml native.ml
  $ run native rgb.ml
  65536 pixel offsets, 13 buffer lengths and 78 batch settings passed
