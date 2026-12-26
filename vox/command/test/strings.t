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

Strings of the same length can differ. A message says nothing about the loop that Vox wrote.

  $ echo 'let same (a : string) b = String.length a <> String.length b || a = b [@@vox.check]' > same.ml
  $ vox check same.ml 2>&1 | head -1 | cut -c1-28
  same.ml:1:27: V110 same with
  $ echo 'let first (a : string) b = a <> b || a = "" || a.[0] = b.[0] [@@vox.check]' > first.ml
  $ vox check first.ml 2>&1 | head -1
  first.ml:1:28: V302 first needs a proof of a true result on this path. Use vox model first.ml --goal first for a template.
