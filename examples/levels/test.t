Assertions belong to checked execution, including their own evaluation.

  $ . ../test.sh
  $ edit levels.ml '100 then 100' '100 then 101'
  $ vox diagnose levels.ml --run
  levels.ml:3:3: V110 clip with n = 101 fails because the assertion is false. Native call produced Assert_failure.
  [1]
  $ restore levels.ml
  $ edit levels.ml 'dark = 100' 'dark = 101'
  $ vox diagnose levels.ml --run
  levels.ml:15:7: V110 invert with ~jobs:2 ~grain:1, a = [: -1 :], callback position 0 fails because the assertion is false. Sequential publication stops at position 0. Native call produced Assert_failure.
  [1]
  $ restore levels.ml
  $ edit levels.ml '      dark' '      assert (dark = 100 - light);
  >       dark'
  $ edit levels.ml ' dark = 100 - ' ' dark = '
  $ vox diagnose levels.ml --run
  levels.ml:16:7: V110 invert with ~jobs:2 ~grain:1, a = [: -1 :], callback position 0 fails because the assertion is false. Sequential publication stops at position 0. Native call produced Assert_failure.
  [1]
  $ restore levels.ml
  $ edit levels.ml '100 else n' '100 else assert false'
  $ vox diagnose levels.ml --run
  levels.ml:2:57: V110 clip with n = 0 fails because the assertion is false. Native call produced Assert_failure.
  [1]
  $ restore levels.ml
  $ edit levels.ml '0 <= x && x <= 100' 'n + 1 > n'
  $ vox diagnose levels.ml --run
  levels.ml:3:11: V110 clip with n = max_int fails because max_int + 1 wraps to min_int. Native call produced Assert_failure.
  [1]
  $ restore levels.ml
  $ check levels.ml
  Both AnTT kernels checked 3 claims and 24 scheduler claims without axioms.
  levels.ml
       1  clip  safety by Vox
       6  normalize  safety by Vox
      10  invert  safety by Vox
  Claims cover assertions on each path they reach under the stated conditions.
  normalize checks ~jobs then ~grain and rejects nonpositive values.
  normalize requires pool on its owning coordinator inside with_pool with no other active batch.
  invert checks ~jobs then ~grain and rejects nonpositive values.
  invert requires pool on its owning coordinator inside with_pool with no other active batch.
  clip asserts a condition at 3:3.
  invert asserts a condition at 15:7.
  $ run main levels.ml
  0 0 0 20 99 100 100 100
  100 100 100 80 1 0 0 0
  $ cp tests/native.ml native.ml
  $ run native levels.ml
  2001 scalar inputs and 100 batches passed
