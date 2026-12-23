Check strict defaults, checked extraction and the value at each position.

  $ . ../test.sh
  $ cat > mistake.ml <<'EOF'
  > let load defaults = Option.value (Some 7) ~default:(Iarray.get defaults 0)
  > EOF
  $ vox diagnose mistake.ml --run
  mistake.ml:1:52: V110 load with defaults = [: :] fails because index 0 is outside an array of length 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ cat > mistake.ml <<'EOF'
  > let load n = Option.value ~default:(n + 1) (Some 7)
  > EOF
  $ vox diagnose mistake.ml --run
  mistake.ml:1:36: V110 load with n = max_int fails because max_int + 1 wraps to min_int. Native call produced 7.
  [1]
  $ cat > lazy_default.ml <<'EOF'
  > let load defaults =
  >   match Some 7 with
  >   | Some v -> v
  >   | None -> Iarray.get defaults 0
  > let known (x : int option) =
  >   if Option.is_some x then Option.get x else 0
  > EOF
  $ check lazy_default.ml
  Both AnTT kernels checked 2 claims without axioms.
  lazy_default.ml
       1  load  safety by Vox
       5  known  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ cat > empty_input.ml <<'EOF'
  > let () =
  >   Printf.printf "%d %d %d\n" (Lazy_default.load [: :])
  >     (Lazy_default.known None) (Lazy_default.known (Some 1))
  > EOF
  $ run empty_input lazy_default.ml
  7 0 1
  $ cat > mistake.ml <<'EOF'
  > let load (x : int option) (y : int option) =
  >   if Option.is_some x then Option.get y else 0
  > EOF
  $ vox diagnose mistake.ml --run
  mistake.ml:2:28: V110 load with x = Some (0), y = None fails because Option.get receives None. Native call produced Invalid_argument "option is None".
  [1]
  $ edit config.ml 'Option.is_none' 'Option.is_some'
  $ vox diagnose config.ml --run
  config.ml:10:42: V110 read with fallback = 0, x = None fails because the call to extract requires present(None). Native test present returned false. Native call produced Invalid_argument "option is None".
  [1]
  $ restore config.ml
  $ edit config.ml 'value ~default:fallback' 'get'
  $ vox diagnose config.ml --run
  config.ml:20:15: V110 fill with ~jobs:2 ~grain:1, fallback = 0, values = [: None :], callback position 0 fails because Option.get receives None. Sequential publication stops at position 0. Native call produced Invalid_argument "option is None".
  [1]
  $ restore config.ml
  $ edit config.ml 'value ~default:fallback' 'value ~default:0'
  $ vox diagnose config.ml --run
  config.ml:19:3: V110 fill with ~jobs:2 ~grain:1, fallback = 1, values = [: None :], callback position 0 fails because the result violates expected(1, [: None :], 0, 0). Native test expected returned false. Native call produced 0.
  [1]
  $ restore config.ml
  $ check config.ml
  Both AnTT kernels checked 8 claims and 24 scheduler claims without axioms.
  config.ml
       1  present  safety by Vox
       2  extract  contract by Vox
       4  chosen  safety by Vox
       9  read  contract by Vox
      12  choose  contract by Vox
      14  expected  safety by Vox
      18  fill  contract by Vox
      22  select  contract by Vox
  fill checks ~jobs then ~grain and rejects nonpositive values.
  fill requires pool on its owning coordinator inside with_pool with no other active batch.
  select checks ~jobs then ~grain and rejects nonpositive values.
  select requires pool on its owning coordinator inside with_pool with no other active batch.
  extract requires present
  read ensures chosen
  choose ensures chosen
  fill ensures_each expected
  select ensures_each expected
  $ run main config.ml
  10 42 0 10
  10 42 0 10
  $ cp tests/native.ml native.ml
  $ run native config.ml
  30 scalar cases, 300 pairs of batches passed
