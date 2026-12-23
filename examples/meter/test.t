Check the same guard in a scalar function and a scheduled worker.

  $ . ../test.sh
  $ edit dial.ml '
  >   | Some n when n < max_int -> n + 1' '
  >   | Some n when n <= max_int -> n + 1'
  $ vox diagnose dial.ml --run
  dial.ml:7:33: V110 tick with arg = Some (max_int) fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ restore dial.ml
  $ edit dial.ml '
  >   | Some n when n < max_int -> n + 1' '
  >   | Some n when n + 1 > n -> n + 1'
  $ vox diagnose dial.ml --run
  dial.ml:7:17: V110 tick with arg = Some (max_int) fails because max_int + 1 wraps to min_int. Native call produced 4611686018427387903.
  [1]
  $ restore dial.ml
  $ edit dial.ml '
  >   | Some n when n < max_int -> n + 1' '
  >   | Some n when n < max_int -> n'
  $ vox diagnose dial.ml --run
  dial.ml:6:1: V110 tick with arg = Some (0) fails because the result violates exact(Some (0), 0). Native test exact returned false. Native call produced 0.
  [1]
  $ restore dial.ml
  $ edit dial.ml 'inside table i' '0 <= i && i <= Iarray.length table'
  $ vox diagnose dial.ml --run
  dial.ml:15:55: V110 read with table = [: :], fallback = 0, arg = Some (0) fails because the call to cell requires inside([: :], 0). Native test inside returned false. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ restore dial.ml
  $ edit dial.ml 'inside table j' 'j >= 0'
  $ vox diagnose dial.ml --run
  dial.ml:34:31: V110 sample with ~jobs:2 ~grain:1, table = [: :], fallback = 0, keys = [: Some (0) :], callback position 0 fails because the call to cell requires inside([: :], 0). Native test inside returned false. Sequential publication stops at position 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ restore dial.ml
  $ check dial.ml
  Both AnTT kernels checked 8 claims and 24 scheduler claims without axioms.
  dial.ml
       1  exact  safety by Vox
       6  tick  contract by Vox
      11  inside  safety by Vox
      12  cell  contract by Vox
      14  read  safety by Vox
      18  batch  safety by Vox
      22  strict  safety by Vox
      30  sample  safety by Vox
  batch checks ~jobs then ~grain and rejects nonpositive values.
  batch requires pool on its owning coordinator inside with_pool with no other active batch.
  strict checks ~jobs then ~grain and rejects nonpositive values.
  strict requires pool on its owning coordinator inside with_pool with no other active batch.
  sample checks ~jobs then ~grain and rejects nonpositive values.
  sample requires pool on its owning coordinator inside with_pool with no other active batch.
  tick ensures exact
  cell requires inside
  $ run main dial.ml
  0 42 true
  42
  -1
  -1
  missing
  $ cp tests/native.ml native.ml
  $ run native dial.ml
  10 readings, 40 lookups, 60 settings and both failure orders passed
