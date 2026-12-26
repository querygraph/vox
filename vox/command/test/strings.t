Compare two strings, in a record and in a list.

  $ cat > shop.ml <<'EOF'
  > type item = { name : string; price : int }
  > let itself (a : item) = a = a [@@vox.check]
  > let rec find wanted = function
  >   | [] -> None
  >   | item :: rest -> if item.name = wanted then Some item.price else find wanted rest
  > let first item rest = find item.name (item :: rest) = Some item.price [@@vox.check]
  > let there name (l : string list) = List.mem name (name :: l) [@@vox.check]
  > let price (l : (string * int) list) name = List.assoc_opt name l
  > let turned (a : string list) b = (a = b) = (b = a) [@@vox.check]
  > let through (a : item list) b c = not (a = b && b = c) || a = c [@@vox.check]
  > let either a b l = a <> b || List.mem (a : string) l = List.mem b l [@@vox.check]
  > type key = Name of string | Number of int | Both of key * key
  > let same (k : key) = k = k [@@vox.check]
  > EOF
  $ vox check shop.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

Strings of the same length can differ, also after the first character.

  $ echo 'let same (a : string) b = String.length a <> String.length b || a = b [@@vox.check]' > same.ml
  $ vox check same.ml 2>&1 | head -1 | cut -c1-28
  same.ml:1:27: V110 same with
  $ echo 'let wrong (a : string) b = String.length a <> String.length b || a = "" || a.[0] <> b.[0] || a = b [@@vox.check]' > wrong.ml
  $ vox check wrong.ml 2>&1 | head -1
  wrong.ml:1:28: V110 wrong with a = "\000\000", b = "\000\001" fails because the checked property returns false.
  $ echo 'let joined (a : string) b = String.length (a ^ b) = String.length a + String.length b [@@vox.check]' > joined.ml
  $ vox check joined.ml 2>&1 | head -1
  joined.ml:1:46: V201 unsupported callee Stdlib.^ in a pure module

Equal strings have equal characters, and there is only one empty string.

  $ cat > parts.ml <<'EOF'
  > let any (a : string) b i = a <> b || i < 0 || i >= String.length a || a.[i] = b.[i] [@@vox.check]
  > let starts s c = String.length s > 0 && s.[0] = c
  > let first a b c = a <> b || starts a c = starts b c [@@vox.check]
  > let empty a b = String.length a > 0 || String.length b > 0 || a = b [@@vox.check]
  > EOF
  $ vox check parts.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.
