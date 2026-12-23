Run two public callers, including every checked schedule and native branch.

  $ . ../test.sh
  $ check telemetry.ml
  Both AnTT kernels checked 6 claims and 12 scheduler claims without axioms.
  telemetry.ml
       1  complete (private)  safety by Vox
       4  same (private)  safety by Vox
      10  unpack (private)  contract by Vox
      15  direct  validated entry by Vox using complete then unpack
      18  gather (private)  contract by Vox
      24  collect  validated entry by Vox using complete then gather
  unpack requires complete ensures_each same
  gather requires complete ensures_each same
  $ run main telemetry.ml
  3 readings 4 0 -3
  incomplete
  0 readings
  $ cp tests/native.ml native.ml
  $ run native telemetry.ml
  68 batches checked twice
  $ change telemetry.ml 'gather xs) else None
  > ' 'gather xs) else None
  > 
  > let other pool ~jobs ~grain (ys : int iarray) =
  >   Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length ys) (fun i -> Iarray.get ys i)
  > ' > mixed.ml
  $ check mixed.ml
  Both AnTT kernels checked 7 claims and 24 scheduler claims without axioms.
  mixed.ml
       1  complete  safety by Vox
       4  same  safety by Vox
      10  unpack  contract by Vox
      15  direct  validated entry by Vox using complete then unpack
      18  gather  contract by Vox
      24  collect  validated entry by Vox using complete then gather
      27  other  safety by Vox
  other checks ~jobs then ~grain and rejects nonpositive values.
  other requires pool on its owning coordinator inside with_pool with no other active batch.
  unpack requires complete ensures_each same
  gather requires complete ensures_each same
  $ change telemetry.ml 'if complete xs then Some (gather xs) else None' 'Some (gather xs)' > bad.ml
  $ check bad.ml
  bad.ml:25:3: V201 expected if valid xs then Some (work xs) else None
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ change telemetry.ml 'Option.get (Iarray.get xs i)' '0' > bad.ml
  $ vox diagnose bad.ml --run
  bad.ml:19:3: V110 gather with xs = [: Some (1) :], callback position 0 fails because the result violates same([: Some (1) :], 0, 0). Native complete accepted the entire input. Native test same returned false. Native call produced 0.
  [1]
  $ change telemetry.ml 'Option.is_some' 'Option.is_none' > bad.ml
  $ vox diagnose bad.ml --run
  bad.ml:11:24: V110 unpack with xs = [: None :], callback position 0 fails because Option.get receives None. Native complete accepted the entire input. Sequential publication stops at position 0. Native call produced Invalid_argument "option is None".
  [1]
  $ change telemetry.ml 'Option.get (Iarray.get xs i)' 'if i = 0 then invalid_arg "missing" else i' > bad.ml
  $ vox diagnose bad.ml --run
  bad.ml:20:29: V110 gather with xs = [: Some (0) :], callback position 0 fails because the checked callback raises Invalid_argument. Native complete accepted the entire input. Sequential publication stops at position 0. Native call produced Invalid_argument "missing".
  [1]
