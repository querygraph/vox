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

Take strings apart. The part has to be there.

  $ cat > parts.ml <<'EOF'
  > let is_label s = String.starts_with ~prefix:"id-" s
  > let name_in s = if is_label s then Some (String.sub s 3 (String.length s - 3)) else None
  > let recognized name = is_label ("id-" ^ name) [@@vox.check]
  > let same s = match name_in s with Some n when n <> "" -> n.[0] = s.[3] | _ -> true [@@vox.check]
  > let source s = String.ends_with ~suffix:".ml" s = (String.length s >= 3 && String.sub s (String.length s - 3) 3 = ".ml") [@@vox.check]
  > let fits p s = not (String.starts_with ~prefix:p s) || String.length p <= String.length s [@@vox.check]
  > EOF
  $ vox check parts.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.
  $ echo 'let two s = String.sub s 0 2' > two.ml
  $ vox check two.ml 2>&1 | head -1
  two.ml:1:13: V110 two with s = "" fails because it raises Invalid_argument.
  $ echo 'let swapped s = String.length s <> 4 || String.sub s 0 2 = String.sub s 2 2 [@@vox.check]' > swapped.ml
  $ vox check swapped.ml 2>&1 | head -1 | cut -c1-34
  swapped.ml:1:17: V110 swapped with

Strings made in two ways can be the same.

  $ cat > same.ml <<'EOF'
  > let nothing s = "" ^ s = s && s ^ "" = s [@@vox.check]
  > let grouped (a : string) b c = (a ^ b) ^ c = a ^ (b ^ c) [@@vox.check]
  > let first_part a b = String.starts_with ~prefix:a (a ^ b) [@@vox.check]
  > let short a b = String.length a < 1000 && String.length b < 1000
  > let last_part a b = String.sub (a ^ b) (String.length a) (String.length b) = b [@@vox.requires short] [@@vox.check]
  > let label name = "id-" ^ name
  > let name_in s = if String.starts_with ~prefix:"id-" s then Some (String.sub s 3 (String.length s - 3)) else None
  > let little s = String.length s < 1000
  > let comes_back s = name_in (label s) = Some s [@@vox.requires little] [@@vox.check]
  > let glued s n = n < 0 || n > String.length s || String.sub s 0 n ^ String.sub s n (String.length s - n) = s [@@vox.check]
  > EOF
  $ vox check same.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

  $ cat > cut.ml <<'EOF'
  > let little s = String.length s < 1000
  > let wrong s = String.sub ("id-" ^ s) 2 (String.length s + 1) = s [@@vox.requires little] [@@vox.check]
  > EOF
  $ vox check cut.ml 2>&1 | head -1 | cut -c1-28
  cut.ml:2:15: V110 wrong with

A list of strings, and a fold that also makes a list.

  $ cat > line.ml <<'EOF'
  > let line words = String.concat ", " words
  > let nothing () = line [] = "" [@@vox.check]
  > let one w = line [ w ] = w [@@vox.check]
  > let two a b = line [ a; b ] = a ^ ", " ^ b [@@vox.check]
  > let tops (l : int list) = List.fold_left_map (fun top x -> (max top x, max top x)) 0 l
  > let as_many (l : int list) = List.length (snd (tops l)) = List.length l [@@vox.check]
  > EOF
  $ vox check line.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

  $ cat > swapped.ml <<'EOF'
  > let wrong a b = String.concat "" [ a; b ] = b ^ a [@@vox.check]
  > EOF
  $ vox check swapped.ml 2>&1 | head -1 | cut -c1-32
  swapped.ml:1:17: V110 wrong with

A function for each character.

  $ cat > loud.ml <<'EOF'
  > let is_small c = c >= 'a' && c <= 'z'
  > let no_small (_ : string) (_ : int) c = not (is_small c)
  > let loud s = String.map Char.uppercase_ascii s [@@vox.ensures_each no_small]
  > let starred (s : string) i c = i <= 0 || i >= String.length s || c = '*'
  > let hide s = String.mapi (fun i c -> if i = 0 then c else '*') s [@@vox.ensures_each starred]
  > let mirrored s i c = i < 0 || i >= String.length s || c = s.[String.length s - 1 - i]
  > let back s = String.init (String.length s) (fun i -> s.[String.length s - 1 - i]) [@@vox.ensures_each mirrored]
  > EOF
  $ vox check loud.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

  $ cat > quiet.ml <<'EOF'
  > let is_small c = c >= 'a' && c <= 'z'
  > let no_small (_ : string) (_ : int) c = not (is_small c)
  > let quiet s = String.map Char.lowercase_ascii s [@@vox.ensures_each no_small]
  > EOF
  $ vox check quiet.ml 2>&1 | head -1 | grep -o 'V[0-9]* quiet'
  V110 quiet

  $ cat > past.ml <<'EOF'
  > let next s = String.mapi (fun i _ -> s.[i + 1]) s
  > EOF
  $ vox check past.ml 2>&1 | head -1
  past.ml:1:38: V110 next with s = "\000", callback position 0 fails because index 1 is outside a string of length 1.

  $ cat > again.ml <<'EOF'
  > let loud s = String.map Char.uppercase_ascii s
  > let same s = loud s = s [@@vox.check]
  > EOF
  $ vox check again.ml 2>&1 | head -1 | cut -c1-29
  again.ml:2:14: V110 same with

Other functions can use what a loop makes.

  $ cat > whole.ml <<'EOF'
  > let loud s = String.map Char.uppercase_ascii s
  > let back s = String.init (String.length s) (fun i -> s.[String.length s - 1 - i])
  > let long s = String.length (loud s) = String.length s [@@vox.check]
  > let once s = loud (loud s) = loud s [@@vox.check]
  > let twice s = back (back s) = s [@@vox.check]
  > let joined a b = loud (a ^ b) = loud a ^ loud b [@@vox.check]
  > let quote s = "> " ^ loud s
  > let marked s = String.starts_with ~prefix:"> " (quote s) [@@vox.check]
  > type spot = { green : bool; size : int }
  > let grow (a : spot iarray) = Iarray.map (fun s -> { s with green = true }) a
  > let green a i =
  >   i < 0 || i >= Iarray.length a
  >   || ((Iarray.get (grow a) i).green && (Iarray.get (grow a) i).size = (Iarray.get a i).size)
  > [@@vox.check]
  > let sign (a : int iarray) = Iarray.map (fun x -> if x > 0 then Some x else None) a
  > let above a i =
  >   i < 0 || i >= Iarray.length a || (match Iarray.get (sign a) i with Some x -> x > 0 | None -> true)
  > [@@vox.check]
  > EOF
  $ vox check whole.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

Every element has to be there before anyone can use one of them.

  $ cat > each.ml <<'EOF'
  > let one (a : int iarray) = Iarray.length a = 1 && Iarray.get a 0 > 0
  > let parts (a : int iarray) = Iarray.mapi (fun i x -> if i = 0 then 100 / x else 0) a [@@vox.requires one]
  > let first a = if Iarray.length a = 1 then Iarray.get (parts a) 0 else 0
  > EOF
  $ vox check each.ml 2>&1 | head -1 | grep -o 'V[0-9]* first'
  V110 first

A loop can be a part of a longer line. Vox moves it to a function of its own.

  $ cat > nested.ml <<'EOF'
  > let size s = String.length (String.map Char.uppercase_ascii s)
  > let kept s = size s = String.length s [@@vox.check]
  > let quiet s = String.map Char.lowercase_ascii (String.map Char.uppercase_ascii s)
  > let long s = String.length (quiet s) = String.length s [@@vox.check]
  > let shout s = "> " ^ String.map Char.uppercase_ascii s
  > let marked s = String.starts_with ~prefix:"> " (shout s) [@@vox.check]
  > let above (a : int iarray) limit = Iarray.length (Iarray.map (fun x -> if x > limit then 1 else 0) a)
  > let same (a : int iarray) limit = above a limit = Iarray.length a [@@vox.check]
  > EOF
  $ vox check nested.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 13 claims without axioms.
  nested.ml
       1  size  safety by Vox
       2  kept  property by Vox
       3  quiet  safety by Vox
       4  long  property by Vox
       5  shout  safety by Vox
       6  marked  property by Vox
       7  above  safety by Vox
       8  same  property by Vox

The proof of such a loop has to hold for all values of the variables that it uses.

  $ cat > divided.ml <<'EOF'
  > let part (a : int iarray) d = if d > 0 then Iarray.length (Iarray.map (fun x -> x / d) a) else 0
  > EOF
  $ vox check divided.ml 2>&1 | head -1
  divided.ml:1:81: V302 The loop in part needs a proof of a positive divisor. It would go wrong with a = [: 0 :], d = 0 because dividing 0 by zero raises Division_by_zero. Vox found no such call, but can't rule it out. Give the loop a function of its own, and say what that accepts with [@@vox.requires].
  $ cat > given.ml <<'EOF'
  > let go f (a : int iarray) = Iarray.length (Iarray.map (fun x -> f x) a)
  > EOF
  $ vox check given.ml 2>&1 | head -1
  given.ml:1:43: V201 move this loop to a function of its own, because it uses a function that is passed in

A promise about a whole string gets the same help as a property.

  $ cat > voice.ml <<'EOF'
  > let up s = String.map Char.uppercase_ascii s
  > let is_up s r = r = up s
  > let twice s = up (up s) [@@vox.ensures is_up]
  > EOF
  $ vox check voice.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 12 claims without axioms.
  voice.ml
       1  up  safety by Vox
       2  is_up  safety by Vox
       3  twice  contract by Vox
  twice ensures is_up
