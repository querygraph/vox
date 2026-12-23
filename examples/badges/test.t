Strings inside records and options, and constants with a length that Vox knows.

  $ . ../test.sh
  $ check badges.ml
  Both AnTT kernels checked 6 claims without axioms.
  badges.ml
       6  title  safety by Vox
      11  printable  safety by Vox
      16  badge  contract by Vox
      21  badges  safety by Vox
      23  greeting  safety by Vox
      24  one_line  property by Vox
  badge ensures printable [guest]
  $ run main badges.ml
  Welcome, Ada 
  Welcome back, Acme **
  Welcome back, Guest ***
  $ cp tests/native.ml native.ml
  $ run native badges.ml
  210 badges agree

Each of these mistakes has a small example

  $ edit badges.ml '-> "Guest"' '-> ""'
  $ vox diagnose badges.ml --run
  badges.ml:18:22: V110 badge with guest = { name = ""; company = None; visits = 0 } fails because index 0 is outside a string of length 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ restore badges.ml
  $ edit badges.ml 'Some c when c <> "" -> c' 'Some c -> c'
  $ vox diagnose badges.ml --run
  badges.ml:18:22: V110 badge with guest = { name = ""; company = Some ""; visits = 0 } fails because index 0 is outside a string of length 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ restore badges.ml
  $ edit badges.ml '"Welcome back"' '"Welcome back!"'
  $ vox diagnose badges.ml --run
  badges.ml:24:22: V110 one_line with guest = { name = ""; company = None; visits = 1 } fails because the checked property returns false. Native call produced false.
  [1]
  $ restore badges.ml
  $ edit badges.ml 'initial = title.[0]' "initial = '?'"
  $ vox diagnose badges.ml --run
  badges.ml:17:3: V110 badge with guest = { name = ""; company = None; visits = 3 } fails because the result violates printable({ name = ""; company = None; visits = 3 }, { title = "Guest"; initial = '?'; stars = 3 }). Native test printable returned false. Native call produced { title = "Guest"; initial = '?'; stars = 3 }.
  [1]
  $ restore badges.ml

An array inside a record has a length and cells of its own

  $ cat > photo.ml <<'EOF'
  > type photo = { width : int; height : int; pixels : int iarray }
  > let most = 10_000
  > let valid p =
  >   0 <= p.width && p.width <= most && 0 <= p.height && p.height <= most
  >   && Iarray.length p.pixels = p.width * p.height
  > let inside p ~x ~y = valid p && 0 <= x && x < p.width && 0 <= y && y < p.height
  > let pixel p ~x ~y = Iarray.get p.pixels (y * p.width + x) [@@vox.requires inside]
  > let brightest p = if Iarray.length p.pixels > 0 then Some (Iarray.get p.pixels 0) else None
  > EOF
  $ check photo.ml
  Both AnTT kernels checked 4 claims without axioms.
  photo.ml
       3  valid  safety by Vox
       6  inside  safety by Vox
       7  pixel  contract by Vox
       8  brightest  safety by Vox
  pixel requires inside
  $ edit photo.ml 'y * p.width + x' 'x * p.width + y'
  $ vox diagnose photo.ml --run
  photo.ml:7:21: V110 pixel with p = { width = 2; height = 1; pixels = [: 0; 0 :] }, x = 1, y = 0 fails because index 2 is outside an array of length 2. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ cat > texts.ml <<'EOF'
  > let digit n = if 0 <= n && n < 10 then "0123456789".[n] else '?'
  > let status n = match n with 200 -> "OK" | 404 -> "Not found" | _ -> ""
  > let short n = String.length (status n) < 10 [@@vox.check]
  > let parse s = if s = "yes" then Ok true else if s = "no" then Ok false else Error "yes or no?"
  > let at_least (_ : bool) (_ : string) s r = String.length r >= String.length s
  > let pick first a b = if first && String.length a >= String.length b then a else b [@@vox.ensures at_least]
  > EOF
  $ check texts.ml
  Both AnTT kernels checked 6 claims without axioms.
  texts.ml
       1  digit  safety by Vox
       2  status  safety by Vox
       3  short  property by Vox
       4  parse  safety by Vox
       5  at_least  safety by Vox
       6  pick  contract by Vox
  pick ensures at_least
  $ cat > no.ml <<'EOF'
  > let first s = (if s = "" then "" else s).[0]
  > EOF
  $ vox diagnose no.ml --run
  no.ml:1:15: V110 first with s = "" fails because index 0 is outside a string of length 0. Native call produced Invalid_argument "index out of bounds".
  [1]

An argument can be left out, and unit is a type like any other

  $ cat > steps.mli <<'EOF'
  > val at_least : int option -> int -> int -> bool
  > val step : ?by:int -> int -> int [@@vox.ensures at_least]
  > val hello : ?title:string -> string -> string
  > EOF
  $ cat > steps.ml <<'EOF'
  > let at_least (_ : int option) (n : int) r = r >= n
  > let step ?(by = 1) n = if n < 1000 && 0 <= by && by < 1000 then n + by else n [@@vox.ensures at_least]
  > let hello ?title name = match title with Some t when t <> "" -> t | _ -> name
  > EOF
  $ cat > walk.ml <<'EOF'
  > type pace = A | B of int
  > let twice n = Steps.step (Steps.step ~by:3 n)
  > let far n = twice n >= n [@@vox.check]
  > let doctor name = String.length (Steps.hello ~title:"Dr" name) = 2 [@@vox.check]
  > let same ?title () = Steps.hello ?title "x"
  > let pace n = if n > 0 then Ok (if Steps.step n > 5 then B n else A) else Error ()
  > let moves n = match pace n with Ok (B m) -> m = n | Ok A -> n > 0 | Error () -> n <= 0 [@@vox.check]
  > EOF
  $ echo '{ "modules": [ "steps.ml", { "file": "walk.ml", "using": "steps.ml" } ] }' > vox.project.json
  $ check .
  Target steps.ml
  Both AnTT kernels checked 3 claims without axioms.
  steps.ml
       1  at_least  safety by Vox
       2  step  contract by Vox
       3  hello  safety by Vox
  step ensures at_least
  Target walk.ml
  Both AnTT kernels checked 6 claims without axioms.
  walk.ml
       2  twice  safety by Vox
       3  far  property by Vox
       4  doctor  property by Vox
       5  same  safety by Vox
       6  pace  safety by Vox
       7  moves  property by Vox
  $ cat > no.ml <<'EOF'
  > let step ?(by = 1) n = n + by
  > EOF
  $ vox diagnose no.ml --run
  no.ml:1:24: V110 step with by = None, n = max_int fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ cat > no.ml <<'EOF'
  > let right (n : int) (r : (int, unit) result) = r = Ok n || r = Error ()
  > let wrong n = if n > 5 then Ok 5 else Error () [@@vox.ensures right]
  > EOF
  $ vox diagnose no.ml --run
  no.ml:2:15: V110 wrong with n = 6 fails because the result violates right(6, Ok 5). Native test right returned false. Native call produced Ok 5.
  [1]
