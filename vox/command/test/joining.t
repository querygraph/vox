Put strings together, and read what comes out.

  $ cat > label.ml <<'EOF'
  > let label name = "id-" ^ name
  > let tagged s = let t = label s in t.[0] = 'i' && t.[1] = 'd' && t.[2] = '-' [@@vox.check]
  > let adds a b = String.length (a ^ b) = String.length a + String.length b [@@vox.check]
  > let front a b i = i < 0 || i >= String.length a || (String.cat a b).[i] = a.[i] [@@vox.check]
  > let short a b c = String.length a < 1000 && String.length b < 1000 && String.length c < 1000
  > let middle a b c = b = "" || (a ^ b ^ c).[String.length a] = b.[0] [@@vox.requires short] [@@vox.check]
  > let rec join = function [] -> "" | [ x ] -> x | x :: rest -> x ^ ", " ^ join rest
  > let one x = join [ x ] = x [@@vox.check]
  > EOF
  $ vox check label.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

The order matters.

  $ echo 'let turned a b = a ^ b = b ^ a [@@vox.check]' > turned.ml
  $ vox check turned.ml 2>&1 | head -1 | cut -c1-32
  turned.ml:1:18: V110 turned with

No computer holds a string of [max_int] characters, so it is no example.

  $ echo 'let longer a b = b = "" || String.length (a ^ b) > String.length a [@@vox.check]' > longer.ml
  $ vox check longer.ml 2>&1 | head -1 | grep -o 'V302\|V110\|too long for any computer'
  V302
  too long for any computer

An empty string has no characters to read.

  $ echo 'let first s i = i < 0 || i >= String.length ("" ^ s) || ("" ^ s).[i] = s.[i] [@@vox.check]' > empty.ml
  $ echo 'let none i = i < 0 || i >= String.length "" [@@vox.check]' >> empty.ml
  $ vox check empty.ml 2>&1 | head -1
  Both AnTT kernels checked 2 claims without axioms.
