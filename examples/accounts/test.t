A till in one file, and the type of an account in another.

  $ . ../test.sh
  $ check .
  Target account.ml
  Both AnTT kernels checked 2 claims without axioms.
  account.ml
       3  can_pay  safety by Vox
       6  pay  contract by Vox
  pay requires can_pay
  Target till.ml
  Both AnTT kernels checked 2 claims without axioms.
  till.ml
       4  fair  safety by Vox
       9  charge  contract by Vox
  charge ensures fair [int]
  $ run main .
  Ada has 70 left
  Ben has 20 left
  Cy has 100 left
  $ cp tests/native.ml native.ml
  $ run native .
  200 payments passed

The till needs its condition, and a change of the condition can break the till

  $ edit till.ml 'if can_pay price account then pay price account else account' 'pay price account'
  $ vox diagnose till.ml --using account.ml --run
  till.ml:10:3: V110 charge with price = 0, account = { balance = 0; frozen = true } fails because the call to Account.pay requires Account.can_pay(0, { balance = 0; frozen = true }). Native test Account.can_pay returned false. Native call produced { balance = 0; frozen = true }.
  [1]
  $ restore till.ml
  $ edit account.ml 'not account.frozen && ' ''
  $ check .
  till.ml:10:3: V110 charge with price = 1, account = { balance = 1; frozen = true } fails because the result violates fair(1, { balance = 1; frozen = true }, { balance = 0; frozen = true }).
  The model found a counterexample.
  [1]
  $ vox diagnose till.ml --using account.ml --run
  till.ml:10:3: V110 charge with price = 1, account = { balance = 1; frozen = true } fails because the result violates fair(1, { balance = 1; frozen = true }, { balance = 0; frozen = true }). Native test fair returned false. Native call produced { balance = 0; frozen = true }.
  [1]
  $ restore account.ml
  $ edit account.ml '0 <= price && ' ''
  $ check .
  account.ml:6:50: V110 pay with price = -1, account = { balance = max_int; frozen = false } fails because max_int - (-1) wraps to min_int.
  The model found a counterexample.
  [1]
  $ restore account.ml

The rule includes the definitions in the other file

  $ vox check . --review Till.charge | sed -n '/^Till.charge/,$p' | sed 's/=[0-9a-f]\{64\}$/=DIGEST/'
  Till.charge ensures fair
    Includes Till.fair
    Types Account.account
    To require this contract, add --review Till.charge=DIGEST

Libraries can share types with each other, and a module of types has nothing to prove

  $ cat > color.mli <<'EOF'
  > type color = Red | Green
  > type 'a pair = Pair of 'a * 'a
  > val flip : color -> color
  > EOF
  $ cat > color.ml <<'EOF'
  > type color = Red | Green
  > type 'a pair = Pair of 'a * 'a
  > let flip c = match c with Red -> Green | Green -> Red
  > EOF
  $ cat > signal.mli <<'EOF'
  > open Color
  > type state = Red | Lit of color
  > type lamp = { level : int; on : bool }
  > val swap : state -> state
  > val both : color pair -> bool
  > EOF
  $ cat > signal.ml <<'EOF'
  > open Color
  > type state = Red | Lit of color
  > type lamp = { level : int; on : bool }
  > let swap s = match s with Red -> Red | Lit c -> Lit (flip c)
  > let both (Pair (a, b) : color pair) = a = b
  > EOF
  $ cat > lamps.ml <<'EOF'
  > type own = Red | Blue
  > let twice s = Signal.swap (Signal.swap s) = s [@@vox.check]
  > let mine o s = match o, s with Red, Signal.Red -> true | Blue, Signal.Red -> true
  >   | _, Signal.Lit c -> Color.flip c <> c && Signal.both (Color.Pair (Color.Red, Color.Red)) [@@vox.check]
  > let dark (xs : Signal.lamp iarray) = Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length xs)
  >   (fun i -> let lamp = Iarray.get xs i in not lamp.on || lamp.level <= 0)
  > EOF
  $ mkdir lamps && mv color.ml color.mli signal.ml signal.mli lamps.ml lamps
  $ cat > lamps/vox.project.json <<'EOF'
  > {"modules": ["color.ml", {"file": "signal.ml", "using": "color.ml"},
  >   {"file": "lamps.ml", "using": ["color.ml", "signal.ml"]}]}
  > EOF
  $ check lamps
  Target color.ml
  color.ml has no claims of its own. Both AnTT kernels checked its definitions.
  color.ml
       3  flip  no direct claim
  Target signal.ml
  signal.ml has no claims of its own. Both AnTT kernels checked its definitions.
  signal.ml
       4  swap  no direct claim
       5  both  no direct claim
  Target lamps.ml
  Both AnTT kernels checked 3 claims and 12 scheduler claims without axioms.
  lamps.ml
       2  twice  property by Vox
       3  mine  property by Vox
       5  dark  safety by Vox
  $ change lamps/vox.project.json '["color.ml", "signal.ml"]' '["signal.ml"]' > short.json && mv short.json lamps/vox.project.json
  $ check lamps
  lamps.ml:4:24: V301 lamps.ml calls Color.flip. Add color.ml to the libraries it uses
  [1]

A wrong answer on plain data names the constructors as the author writes them

  $ cat > wrong.ml <<'EOF'
  > let still c = Color.flip c = c [@@vox.check]
  > EOF
  $ cp lamps/color.ml lamps/color.mli .
  $ vox diagnose wrong.ml --using color.ml --run
  wrong.ml:1:1: V110 Wrong.still Color.Red returned false. The property requires true.
  [1]

A type has to be visible

  $ echo 'type t val zero : t -> bool' > hidden.mli
  $ echo 'type t = A let zero A = true' > hidden.ml
  $ echo 'let f x = Hidden.zero x [@@vox.check]' > user.ml
  $ check user.ml --using hidden.ml
  hidden.mli:1:1: V201 expected a public variant or immutable record
  Vox cannot check this construct yet. No proof was issued.
  [1]
