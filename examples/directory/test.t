A function that calls itself, on an array of records.

  $ . ../test.sh
  $ check directory.ml
  Both AnTT kernels checked 4 claims without axioms.
  directory.ml
       6  part_of  safety by Vox
       9  answers  safety by Vox
      14  search  contract by Vox
      24  caller  safety by Vox
  search requires part_of [entry] ensures answers
  $ run main directory.ml
  Edsger
  Ada
  Unknown
  $ cp tests/native.ml native.ml
  $ run native directory.ml
  1034 numbers looked up

A search that can stand still, one that takes a later line, one that reads an empty list, and
one that starts outside it

  $ edit directory.ml '(middle + 1) high' 'middle high'
  $ check directory.ml
  directory.ml:14:1: V110 search with book = [: { number = -1; name = "\002" } :], number = 1, low = 0, high = 1 never ends, because it calls itself with the same arguments again.
  The model found a counterexample.
  [1]
  $ restore directory.ml
  $ edit directory.ml 'if entry.number = number' 'if entry.number >= number'
  $ vox diagnose directory.ml --run
  directory.ml:15:3: V110 search with book = [: { number = 1; name = "" } :], number = 0, low = 0, high = 1 fails because the result violates answers([: { number = 1; name = "" } :], 0, 0, 1, Some 0). Native test answers returned false. Native call produced Some 0.
  [1]
  $ restore directory.ml
  $ edit directory.ml 'if low = high' 'if low > high'
  $ vox diagnose directory.ml --run
  directory.ml:18:17: V110 search with book = [: :], number = 0, low = 0, high = 0 fails because index 0 is outside an array of length 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ restore directory.ml
  $ edit directory.ml 'number 0 (Iarray' 'number 1 (Iarray'
  $ vox diagnose directory.ml --run
  directory.ml:25:9: V110 caller with book = [: :], number = 0 fails because the call to search requires part_of([: :], 0, 1, 0). Native test part_of returned false. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ restore directory.ml

An integer that gets smaller or larger, or a difference, or a sum

  $ cat > numbers.ml <<'EOF'
  > let rec gcd a b = if b <= 0 then a else gcd b (a mod b)
  > let rec even n = if n = 0 then true else if n < 0 then false else not (even (n - 1))
  > let rec up low high = if low < high then up (low + 1) high else low
  > let positive a b = a > 0 && b > 0
  > let shorter (a : int) (b : int) r = 1 <= r && r <= a && r <= b
  > let rec common a b = if a = b then a else if a > b then common (a - b) b else common a (b - a)
  > [@@vox.requires positive] [@@vox.ensures shorter]
  > let tile a = if a > 0 then common a 12 <= 12 else true [@@vox.check]
  > let rec last (none : 'a) xs i = if i < 0 || i >= Iarray.length xs then none else last (Iarray.get xs i) xs (i + 1)
  > type pace = { every : int; rest : int option }
  > let rec slow pace n = if n <= 0 then pace else slow (match pace.rest with None -> { pace with rest = Some n } | Some k -> { every = k; rest = None }) (n - 1)
  > EOF
  $ check numbers.ml
  Both AnTT kernels checked 9 claims without axioms.
  numbers.ml
       1  gcd  safety by Vox
       2  even  safety by Vox
       3  up  safety by Vox
       4  positive  safety by Vox
       5  shorter  safety by Vox
       6  common  contract by Vox
       8  tile  property by Vox
       9  last  safety by Vox
      11  slow  safety by Vox
  common requires positive ensures shorter

A library can offer one with a rule

  $ cat > steps.mli <<'EOF'
  > val positive : int -> int -> bool
  > val shorter : int -> int -> int -> bool
  > val common : int -> int -> int [@@vox.requires positive] [@@vox.ensures shorter]
  > val down : int -> int
  > EOF
  $ cat > steps.ml <<'EOF'
  > let positive a b = a > 0 && b > 0
  > let shorter (a : int) (b : int) r = 1 <= r && r <= a && r <= b
  > let rec common a b = if a = b then a else if a > b then common (a - b) b else common a (b - a)
  > [@@vox.requires positive] [@@vox.ensures shorter]
  > let rec down n = if n > 0 then down (n - 1) else 0
  > EOF
  $ cat > one.ml <<'EOF'
  > let tile a = if a > 0 then Steps.common a 12 <= 12 else true [@@vox.check]
  > EOF
  $ cat > two.ml <<'EOF'
  > type size = Small | Tile of int
  > let size a = if a > 1 then Tile (Steps.common a 12) else Small
  > let fits a = match size a with Tile n -> n <= 12 | Small -> true [@@vox.check]
  > EOF
  $ echo '{ "modules": [ "steps.ml", { "file": "one.ml", "using": "steps.ml" }, { "file": "two.ml", "using": "steps.ml" } ] }' > vox.project.json
  $ check .
  Target steps.ml
  Both AnTT kernels checked 5 claims without axioms.
  steps.ml
       1  positive  safety by Vox
       2  shorter  safety by Vox
       3  common  contract by Vox, rule for callers by Vox
       5  down  safety by Vox
  common requires positive ensures shorter
  Target one.ml
  Both AnTT kernels checked 1 claim without axioms.
  one.ml
       1  tile  property by Vox
  Relies on the rules of Steps.common. Each library has its own proof.
  Target two.ml
  Both AnTT kernels checked 2 claims without axioms.
  two.ml
       2  size  safety by Vox
       3  fits  property by Vox
  $ echo 'let zero n = Steps.down n' > one.ml
  $ check .
  one.ml:1:14: V201 say what Steps.down returns with [@@vox.ensures], because it calls itself
  Vox cannot check this construct yet. No proof was issued.
  [1]

What Vox refuses

  $ refuse() { echo "$1" > refused.ml; check refused.ml; }
  $ refuse 'let rec forever n = if n = 0 then 0 else forever n'
  refused.ml:1:1: V110 forever with n = 1 never ends, because it calls itself with the same arguments again.
  The model found a counterexample.
  [1]
  $ refuse 'let rec spin n = if n = 5 then spin n else 0 let rec outer n = if n = 0 then 0 else outer (spin n)'
  refused.ml:1:1: V110 spin with n = 5 never ends, because it calls itself with the same arguments again.
  The model found a counterexample.
  [1]
  $ refuse 'let small n = n = 0 let rec forever n = if n = 0 then 0 else forever n [@@vox.requires small]'
  refused.ml:1:21: V302 forever needs a proof that it ends. In every call to itself, pass on a part of a list or a tree, or make an integer argument, or the difference or sum of two, smaller or larger.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose refused.ml --run
  [1]
  $ refuse 'let rec down n = if n = 0 then 0 else down (n - 1)'
  refused.ml:1:44: V110 down with n = min_int fails because min_int - 1 wraps to max_int.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose refused.ml --run
  [1]
  $ refuse 'let rec total = function [] -> 0 | x :: rest -> max x (total rest)'
  V301 Vox check failed. mark a Boolean property with [@@vox.check] or write a law in refused.antt
  [1]
  $ refuse 'let rec depth n = if n <= 0 then 0 else 1 + depth (n - 1)'
  refused.ml:1:41: V302 depth needs a proof of a result within min_int and max_int. Say what depth returns with [@@vox.ensures], because Vox doesn't look inside a function that calls itself. Use vox model refused.ml --goal depth for a template.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose refused.ml --run
  [1]
