One compiler identity, independently checked integer and Boolean uses.

  $ . ../test.sh
  $ check probe.ml
  Both AnTT kernels checked 7 claims without axioms.
  probe.ml
       1  inside  safety by Vox
       3  reading  contract by Vox
       7  enabled  contract by Vox
      11  some (private)  safety by Vox
      12  none (private)  safety by Vox
      14  correct  safety by Vox
      19  sample  contract by Vox
  reading requires inside [int]
  enabled requires inside [bool]
  sample ensures correct
  $ run main probe.ml
  level 0
  level 18
  unavailable
  unavailable
  $ cp tests/native.ml native.ml
  $ run native probe.ml
  39858 checked probes
  $ change probe.ml 'if inside levels i && inside flags i && enabled' 'if inside levels i && inside levels i && enabled' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:20:44: V110 sample with levels = [: 0 :], flags = [: :], i = 0 fails because the call to enabled requires inside([: :], 0). Native test inside returned false. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ change probe.ml 'enabled flags i' 'not (enabled flags i)' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:20:3: V110 sample with levels = [: 0 :], flags = [: true :], i = 0 fails because the result violates correct([: 0 :], [: true :], 0, None). Native test correct returned false. Native call produced None.
  [1]
  $ change probe.ml '= i && i <' '= i && i <=' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:4:9: V110 reading with xs = [: :], i = 0 fails because index 0 is outside an array of length 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ change probe.ml ' inside xs' ' inside (xs : int iarray)' > mistake.ml
  $ check mistake.ml
  mistake.ml:15:43: V202 Error: This expression has type int but an expression was expected of type
           bool
  [1]
  $ cat > mistake.ml <<'EOF'
  > let inside (xs : int iarray) i = 0 <= i && i < Iarray.length xs
  > 
  > let reading (xs : int iarray) i =
  >   max 0 (Iarray.get xs i)
  > [@@vox.requires inside]
  > 
  > let enabled (xs : bool iarray) i =
  >   Iarray.get xs i
  > [@@vox.requires inside]
  > 
  > EOF
  $ check mistake.ml
  mistake.ml:9:1: V301 enabled requires inside. Expected the same arguments and a Boolean answer. inside has type int iarray -> int -> bool. This use needs bool iarray -> int -> bool.
  [1]
  $ cat > mistake.ml <<'EOF'
  > let inside xs i = 0 <= i && i < Iarray.length xs
  > 
  > let reading (xs : int iarray) i =
  >   max 0 (Iarray.get xs i)
  > [@@vox.requires inside]
  > 
  > let enabled (xs : bool iarray) i =
  >   Iarray.get xs i
  > [@@vox.requires inside]
  > 
  > let some (x : int option) = Option.is_some x
  > let none (x : int option) = Option.is_none x
  > 
  > let correct levels flags i value =
  >   if inside levels i && inside flags i && Iarray.get flags i then
  >     some value && Option.get value = max 0 (Iarray.get levels i)
  >   else none value
  > 
  > let sample levels flags i =
  >   if inside levels i && inside flags i && enabled flags i then
  >     Some (Iarray.get levels i)
  >   else None
  > [@@vox.ensures correct]
  > EOF
  $ check mistake.ml
  mistake.ml:23:1: V301 sample ensures correct. Expected the same arguments followed by the result and a Boolean answer. correct has type int iarray -> bool iarray -> int -> int option -> bool. This use needs 'a iarray -> bool iarray -> int -> 'a option -> bool.
  [1]
  $ edit probe.mli "inside : 'a" 'inside : int'
  $ check probe.ml
  probe.mli:1:1: V201 expected the full implementation type of inside without specialization
  Vox cannot check this construct yet. No proof was issued.
  [1]
