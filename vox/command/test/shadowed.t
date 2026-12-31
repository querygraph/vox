A library can give a name two values. Its clients get the second one, and Vox may only write out
a constant that is still the value of its name at the end.

  $ cat > shop.ml <<'END'
  > [@@@vox.only price]
  > let limit = 10
  > let limit = String.length (Sys.getcwd ()) + limit + 1000
  > module Inner = struct
  >   let limit = 10
  >   let limit = String.length (Sys.getcwd ()) + limit + 1000
  > end
  > let fresh = String.length (Sys.getcwd ())
  > let fresh = 10
  > let valid n = 0 <= n && n < 100
  > let price n = n + 1 [@@vox.requires valid]
  > END
  $ cat > shop.mli <<'END'
  > val limit : int
  > module Inner : sig val limit : int end
  > val fresh : int
  > val valid : int -> bool
  > val price : int -> int [@@vox.requires valid]
  > END
  $ client() {
  >   printf 'let right (_ : int) r = r = 10\nlet get (_ : int) = Shop.%s [@@vox.ensures right]\n' "$1" > client.ml
  >   vox check client.ml --using shop.ml 2>&1 | grep '^client.ml:\|^get '
  > }

The first value of this name is 10. The program has another one, so there is no proof that it is 10.

  $ client limit
  client.ml:2:21: V201 Shop.limit is not a number, a character, a Boolean or text. Export a function that returns it
  $ client Inner.limit
  client.ml:2:21: V201 Shop.Inner.limit is not a number, a character, a Boolean or text. Export a function that returns it

Here the constant comes last.

  $ client fresh
  get ensures right

The compiled program says the same.

  $ echo 'let () = Printf.printf "%b %b %b\n" (Shop.limit = 10) (Shop.Inner.limit = 10) (Shop.fresh = 10)' > main.ml
  $ ocamlopt.opt -w -a shop.mli shop.ml main.ml -o main.exe && ./main.exe
  false false true
