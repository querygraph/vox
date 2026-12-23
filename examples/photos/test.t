Accept, decline, and run the next frame on the very same pool.

  $ . ../test.sh
  $ check photos.ml
  Both AnTT kernels checked 8 claims and 24 scheduler claims without axioms.
  photos.ml
       1  pixels (private)  safety by Vox
       4  inverted (private)  safety by Vox
       9  loop (private)  contract by Vox
      14  direct  validated entry by Vox using pixels then loop
      17  frame (private)  contract by Vox
      23  fresh  validated entry by Vox using pixels then frame
      26  next (private)  contract by Vox
      32  reuse  validated entry by Vox using pixels then next
  next requires pool on its owning coordinator inside with_pool with no other active batch.
  reuse requires workers on its owning coordinator inside with_pool with no other active batch.
  loop requires pixels ensures_each inverted
  frame requires pixels ensures_each inverted
  next requires pixels ensures_each inverted
  $ run main photos.ml
  negative 255 127 0
  invalid frame
  negative 0 128 255
  $ cp tests/native.ml native.ml
  $ run native photos.ml
  219 frame calls checked
  $ change photos.ml 'let reuse ' 'let reuse (p : Aurox.Parallel.pool) ' > bad.ml
  $ check bad.ml
  bad.ml:33:32: V201 pass a single first pool parameter directly as ~pool to Parallel.init or Scheduler.map, or as the first argument of a guarded parallel call
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ change photos.ml 'workers (xs : int iarray)' '(xs : int iarray) workers' > bad.ml
  $ check bad.ml
  bad.ml:32:1: V201 pass a single first pool parameter directly as ~pool to Parallel.init or Scheduler.map, or as the first argument of a guarded parallel call
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ change photos.ml 'next workers' 'next (let p = workers in p)' > bad.ml
  $ check bad.ml
  bad.ml:33:32: V201 pass a single first pool parameter directly as ~pool to Parallel.init or Scheduler.map, or as the first argument of a guarded parallel call
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ change photos.ml 'workers xs' 'workers (Iarray.map succ xs)' > bad.ml
  $ check bad.ml
  bad.ml:33:40: V201 pass the same unmodified arguments in order to the validator and worker
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ change photos.ml '> 0 <= x && x <= 255' '> 0 <= x && x <= 256' > bad.ml
  $ vox diagnose bad.ml --run
  bad.ml:10:3: V110 loop with xs = [: 256 :], callback position 0 fails because the result violates inverted([: 256 :], 0, -1). Native pixels accepted the entire input. Native test inverted returned false. Native call produced -1.
  [1]
  $ change photos.ml 'pool ~jobs:8 ~grain:256 (Iarray.length xs)
  >     (fun i -> 255 - Iarray.get xs i)' 'pool ~jobs:8 ~grain:256 (Iarray.length xs)
  >     (fun i -> 254 - Iarray.get xs i)' | change - 'fun i -> 255' 'fun i -> 254' > bad.ml
  $ vox diagnose bad.ml --run
  bad.ml:18:3: V110 frame with xs = [: 0 :], callback position 0 fails because the result violates inverted([: 0 :], 0, 254). Native pixels accepted the entire input. Native test inverted returned false. Native call produced 254.
  [1]
