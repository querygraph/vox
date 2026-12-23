Read, match and scan a string, one byte at a time.

  $ . ../test.sh
  $ check name.ml
  Both AnTT kernels checked 13 claims without axioms.
  name.ml
       1  letter  safety by Vox
       2  digit  safety by Vox
       4  keyword  safety by Vox
       6  allowed  safety by Vox
       9  clean  contract by Vox
      13  starts  safety by Vox
      14  initial  contract by Vox
      16  valid  safety by Vox
      18  in_range  safety by Vox
      19  value  contract by Vox
      24  so_far  safety by Vox
      25  fits  safety by Vox
      26  digits  contract by Vox
  clean test allowed
  initial requires starts
  value ensures in_range [char]
  digits ensures fits invariant so_far
  $ run main name.ml
  x86_64 starts with x and has 4 digits
  "let" is not a name
  "64bit" is not a name
  "two words" is not a name
  "" is not a name
  $ cp tests/native.ml native.ml
  $ run native name.ml
  256 bytes and 3621 strings passed

Every fault has a string that shows it, and the compiled program agrees

  $ fault() { edit name.ml "$1" "$2"; vox diagnose name.ml --run; restore name.ml; }
  $ fault 'let starts s = String.length s > 0 && ' 'let starts s = '
  name.ml:13:23: V110 starts with s = "" fails because index 0 is outside a string of length 0. Native call produced Invalid_argument "index out of bounds".
  $ fault '0 <= i && i < String.length s' '0 <= i && i <= String.length s'
  name.ml:7:45: V110 allowed with s = "", i = 0 fails because index 0 is outside a string of length 0. Native call produced Invalid_argument "index out of bounds".
  $ fault "for_all (fun c -> letter c || digit c)" "for_all (fun c -> letter c)"
  name.ml:9:15: V110 clean with s = "0", search position 0 fails because it returned false but a scan using allowed gives true. Native search returned false. Scanning with allowed gave true.
  $ fault "Char.code c - Char.code '0'" "Char.code c - Char.code '1'"
  name.ml:19:1: V110 value with arg = '0' fails because the result violates in_range('0', -1). Native test in_range returned false. Native call produced -1.
  $ fault "'0'..'9' as c" "'0'..':' as c"
  name.ml:19:1: V110 value with arg = ':' fails because the result violates in_range(':', 10). Native test in_range returned false. Native call produced 10.
  $ fault "if digit c then total + 1" "if digit c then total + 2"
  name.ml:27:3: V110 digits with s = "0" fails because the invariant so_far("0", 1, 2) fails after 1 element. Native test so_far returned false. Native call produced 2.

A character is a byte. Its code fits, and a string can be as long as max_int

  $ cat > codes.ml <<'EOF'
  > let byte c = 0 <= Char.code c && Char.code c <= 255 [@@vox.check]
  > let half c = match c with '\000'..'\127' -> true | '\128'..'\255' -> false
  > let same c = half c = (Char.code c < 128) [@@vox.check]
  > let next c = Char.code c + 1
  > let is_let s = s = "let"
  > let spelled s r = r = (String.length s = 3 && s.[0] = 'l' && s.[1] = 'e' && s.[2] = 't')
  > let short s = is_let s [@@vox.ensures spelled]
  > let loudest s = String.fold_left (fun m c -> if c > m then c else m) '\000' s
  > let hot s = String.exists (fun c -> c > '\127') s
  > EOF
  $ check codes.ml
  Both AnTT kernels checked 9 claims without axioms.
  codes.ml
       1  byte  property by Vox
       2  half  safety by Vox
       3  same  property by Vox
       4  next  safety by Vox
       5  is_let  safety by Vox
       6  spelled  safety by Vox
       7  short  contract by Vox
       8  loudest  safety by Vox
       9  hot  safety by Vox
  short ensures spelled
  $ cat > days.ml <<'EOF'
  > let days leap n = match n with 2 when leap -> 29 | 2 -> 28 | 4 | 6 | 9 | 11 -> 30 | _ -> 31
  > let long (_ : bool) (_ : int) r = 28 <= r && r <= 31
  > let checked leap n = days leap n [@@vox.ensures long]
  > EOF
  $ check days.ml
  Both AnTT kernels checked 3 claims without axioms.
  days.ml
       1  days  safety by Vox
       2  long  safety by Vox
       3  checked  contract by Vox
  checked ensures long

A library can read text, and workers can share a string

  $ cat > head.mli <<'EOF'
  > val starts : string -> bool
  > val initial : string -> char [@@vox.requires starts]
  > val decimal : char -> int -> bool
  > val value : char -> int [@@vox.ensures decimal]
  > EOF
  $ cat > head.ml <<'EOF'
  > let starts s = String.length s > 0 && s.[0] <> ' '
  > let initial s = s.[0]
  > let decimal (_ : char) n = 0 <= n && n <= 9
  > let value c = match c with '0'..'9' -> Char.code c - Char.code '0' | _ -> 0
  > EOF
  $ cat > marks.ml <<'EOF'
  > let mark s xs = Aurox.Parallel.init ~jobs:4 ~grain:2 (Iarray.length xs) (fun i ->
  >   let at = Iarray.get xs i in 0 <= at && at < String.length s && s.[at] = '_')
  > EOF
  $ check marks.ml
  Both AnTT kernels checked 1 claim and 12 scheduler claims without axioms.
  marks.ml
       1  mark  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ cat > start.ml <<'EOF'
  > let head s = if Head.starts s then Head.initial s else 'x'
  > let twice c = Head.value c * 2
  > let even (_ : char) n = 0 <= n && n <= 18
  > let checked c = twice c [@@vox.ensures even]
  > let any s = String.exists (fun c -> Head.value c > 0) s
  > EOF
  $ check start.ml --using head.ml
  Both AnTT kernels checked 5 claims without axioms.
  head.ml
       1  starts  safety by Vox
       2  initial  contract by Vox
       3  decimal  safety by Vox
       4  value  contract by Vox, rule for callers by Vox
  initial requires starts
  value ensures decimal
  Both AnTT kernels checked 5 claims without axioms.
  start.ml
       1  head  safety by Vox
       2  twice  safety by Vox
       3  even  safety by Vox
       4  checked  contract by Vox
       5  any  safety by Vox
  Relies on the rules of Head.value. Each library has its own proof.
  checked ensures even
  $ echo "let head s = Head.initial s" > start.ml
  $ check start.ml --using head.ml
  start.ml:1:14: V110 head with s = " " fails because the call to Head.initial requires Head.starts(" ").
  The model found a counterexample. To test trusted code locally, run
    vox diagnose start.ml --using head.ml --run
  [1]

What Vox refuses

  $ refuse() { echo "$1" > refused.ml; check refused.ml; }
  $ refuse 'let same (a : string) b = a = b'
  refused.ml:1:27: V201 compare two strings in a loop of your own, or one with a constant
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ refuse 'let codes s = Iarray.init (String.length s) (fun i -> Char.code s.[i])'
  refused.ml:1:27: V201 a string can be longer than any array, so its length can't be the length of one
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ refuse 'let row (c : char) = Iarray.init 3 (fun _ -> c)'
  refused.ml:1:1: V201 use a string instead of an array of characters
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ refuse 'type label = Label of string let ok (Label _) = true [@@vox.check]'
  refused.ml:1:1: V201 keep arrays, strings and characters out of data type declarations
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ refuse 'type char = A | B let same (a : char) = a = a [@@vox.check]'
  refused.ml:1:1: V201 choose another name for this type, because char is built in
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ refuse 'let greeting b = if b then "hello" else ""'
  refused.ml:1:28: V201 compare a string directly with this constant
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ refuse 'let low c = Char.lowercase_ascii c'
  refused.ml:1:13: V201 unsupported callee Stdlib.Char.lowercase_ascii in a pure module
  Vox cannot check this construct yet. No proof was issued.
  [1]
