Exercise the ordinary integer helpers and two endpoints of a stream.

  $ . ../test.sh
  $ cat > mistake.ml <<'EOF'
  > let magnitude n = Int.abs n
  > EOF
  $ vox diagnose mistake.ml --run
  mistake.ml:1:19: V110 magnitude with n = min_int fails because -(min_int) wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ cat > mistake.ml <<'EOF'
  > let capped n = min 0 (Int.succ n)
  > EOF
  $ vox diagnose mistake.ml --run
  mistake.ml:1:22: V110 capped with n = max_int fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ cat > mistake.ml <<'EOF'
  > let max x y = x
  > let ok x = max x 0 >= 0 [@@vox.check]
  > EOF
  $ vox diagnose mistake.ml --run
  mistake.ml:2:12: V110 ok with x = -1 fails because the checked property returns false. Native call produced false.
  [1]
  $ edit signal.ml 'max 0 (Int.pred i)' 'Int.pred i'
  $ vox diagnose signal.ml --run
  signal.ml:12:14: V110 before with ~jobs:2 ~grain:1, a = [: 0 :], callback position 0 fails because index -1 is outside an array of length 1. Sequential publication stops at position 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ restore signal.ml
  $ edit signal.ml 'pred (Iarray.length a)' 'Iarray.length a'
  $ vox diagnose signal.ml --run
  signal.ml:18:31: V110 after with ~jobs:2 ~grain:1, a = [: 0 :], callback position 0 fails because index 1 is outside an array of length 1. Sequential publication stops at position 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ restore signal.ml
  $ check signal.ml
  Both AnTT kernels checked 4 claims and 24 scheduler claims without axioms.
  signal.ml
       1  clip  safety by Vox
       3  change  safety by Vox
       8  before  safety by Vox
      14  after  safety by Vox
  Claims cover assertions on each path they reach under the stated conditions.
  before checks ~jobs then ~grain and rejects nonpositive values.
  before requires pool on its owning coordinator inside with_pool with no other active batch.
  after checks ~jobs then ~grain and rejects nonpositive values.
  after requires pool on its owning coordinator inside with_pool with no other active batch.
  change asserts a condition at 5:3.
  $ run main signal.ml
  0 0 40 140 20 0 200 200
  0 40 140 20 0 200 200 0
  $ cp tests/native.ml native.ml
  $ run native signal.ml
  169 reading pairs and 100 batches passed
