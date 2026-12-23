Check the order in which data and scheduling parameters are validated.

  $ . ../test.sh
  $ check tickets.ml
  Both AnTT kernels checked 8 claims and 24 scheduler claims without axioms.
  tickets.ml
       1  valid (private)  safety by Vox
       4  advances (private)  safety by Vox
       9  step (private)  contract by Vox
      14  direct  validated entry by Vox using valid then step
      17  once (private)  contract by Vox
      23  fresh  validated entry by Vox using valid then once
      26  batch (private)  contract by Vox
      32  next  validated entry by Vox using valid then batch
  once checks ~jobs and rejects nonpositive values.
  batch checks ~jobs then ~grain and rejects nonpositive values.
  batch requires pool on its owning coordinator inside with_pool with no other active batch.
  fresh checks ~jobs after input acceptance and rejects nonpositive values.
  next checks ~jobs then ~grain after input acceptance and rejects nonpositive values.
  next requires workers on its owning coordinator inside with_pool with no other active batch.
  step requires valid ensures_each advances
  once requires valid ensures_each advances
  batch requires valid ensures_each advances
  $ run main tickets.ml
  rejected data
  invalid parallelism
  invalid parallel range
  accepted 1 10
  $ cp tests/native.ml native.ml
  $ run native tickets.ml
  1247 calls checked
  $ change tickets.ml 'batch workers ~jobs ~grain' 'batch workers ~jobs:grain ~grain:jobs' > bad.ml
  $ check bad.ml
  bad.ml:33:47: V201 pass each labelled ~jobs or ~grain parameter directly to its own setting after any pool and before the data, without capturing it
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ change tickets.ml 'batch workers ~jobs' 'batch workers ~jobs:(jobs+1)' > bad.ml
  $ check bad.ml
  bad.ml:33:47: V201 pass each labelled ~jobs or ~grain parameter directly to its own setting after any pool and before the data, without capturing it
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ change tickets.ml '= x && x <' '= x && x <=' > bad.ml
  $ vox diagnose bad.ml --run
  bad.ml:10:14: V110 step with ids = [: max_int :], callback position 0 fails because max_int + 1 wraps to min_int. Native valid accepted the entire input. Native call produced -4611686018427387904.
  [1]
  $ change tickets.ml 'grain (Iarray.length ids)
  >     (fun i -> Iarray.get ids i + 1)' 'grain (Iarray.length ids)
  >     (fun i -> Iarray.get ids i)' | change - ' ids i + 1' ' ids i' > bad.ml
  $ vox diagnose bad.ml --run
  bad.ml:18:3: V110 once with ~jobs:2, ids = [: 0 :], callback position 0 fails because the result violates advances([: 0 :], 0, 0). Native valid accepted the entire input. Native test advances returned false. Native call produced 0.
  [1]
