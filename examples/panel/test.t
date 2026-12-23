Distinguish safe parallel execution from the answer at every live index.

  $ . ../test.sh
  $ edit panel.ml 'grain (Iarray.length counts)
  >     (fun i -> advance (Iarray.get counts i))' 'grain (Iarray.length counts)
  >     (fun _ -> advance (Iarray.get counts 0))'
  $ edit panel.ml 'i -> advance (Iarray.get counts i' '_ -> advance (Iarray.get counts 0'
  $ edit panel.mli '> int iarray -> int iarray
  >   [@@vox.ensures_each correct]
  > ' '> int iarray -> int iarray
  > '
  $ edit panel.mli '  [@@vox.ensures_each correct]
  > ' ''
  $ check panel.ml
  Both AnTT kernels checked 4 claims and 24 scheduler claims without axioms.
  panel.ml
       1  correct  safety by Vox
       6  advance  safety by Vox
       8  press  safety by Vox
      12  again  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  again checks ~jobs then ~grain and rejects nonpositive values.
  again requires pool on its owning coordinator inside with_pool with no other active batch.
  $ restore panel.ml
  $ restore panel.mli
  $ edit panel.ml '256 (Iarray.length counts)
  >     (fun i -> advance (Iarray.get counts i))' '256 (Iarray.length counts)
  >     (fun _ -> advance (Iarray.get counts 0))'
  $ vox diagnose panel.ml --run
  panel.ml:9:3: V110 press with counts = [: 0; max_int :], callback position 1 fails because the result violates correct([: 0; max_int :], 1, 1). Native test correct returned false. Native call produced 1.
  [1]
  $ restore panel.ml
  $ edit panel.ml 'grain (Iarray.length counts)
  >     (fun i -> advance (Iarray.get counts i))' 'grain (Iarray.length counts)
  >     (fun _ -> advance (Iarray.get counts 0))'
  $ vox diagnose panel.ml --run
  panel.ml:13:3: V110 again with ~jobs:2 ~grain:1, counts = [: 0; max_int :], callback position 1 fails because the result violates correct([: 0; max_int :], 1, 1). Native test correct returned false. Native call produced 1.
  [1]
  $ restore panel.ml
  $ edit panel.ml 'then n + 1 ' 'then n '
  $ vox diagnose panel.ml --run
  panel.ml:9:3: V110 press with counts = [: 0 :], callback position 0 fails because the result violates correct([: 0 :], 0, 0). Native test correct returned false. Native call produced 0.
  [1]
  $ restore panel.ml
  $ edit panel.ml '256 (Iarray.length counts)
  >     (fun i -> advance (Iarray.get counts i))' '256 (Iarray.length counts)
  >     (fun i -> if i = 0 then invalid_arg "stopped" else advance (Iarray.get counts i))'
  $ vox diagnose panel.ml --run
  panel.ml:10:29: V110 press with counts = [: 0 :], callback position 0 fails because the checked callback raises Invalid_argument. Sequential publication stops at position 0. Native call produced Invalid_argument "stopped".
  [1]
  $ restore panel.ml
  $ edit panel.mli '> int iarray -> int iarray
  >   [@@vox.ensures_each correct]' '> int iarray -> int iarray
  >   [@@vox.ensures_each advance]'
  $ edit panel.mli 'ensures_each correct' 'ensures_each advance'
  $ check panel.ml
  panel.mli:5:3: V301 press ensures_each advance. Expected the same arguments followed by the position and one result and a Boolean answer. advance has type int -> int. This use needs int iarray -> int -> int -> bool.
  [1]
  $ restore panel.mli
  $ check panel.ml
  Both AnTT kernels checked 4 claims and 24 scheduler claims without axioms.
  panel.ml
       1  correct  safety by Vox
       6  advance  safety by Vox
       8  press  contract by Vox
      12  again  contract by Vox
  again checks ~jobs then ~grain and rejects nonpositive values.
  again requires pool on its owning coordinator inside with_pool with no other active batch.
  press ensures_each correct
  again ensures_each correct
  $ run main panel.ml
  42 true true
  42 true true
  $ cp tests/native.ml native.ml
  $ run native panel.ml
  10 fixed batches and 120 pooled batches passed
