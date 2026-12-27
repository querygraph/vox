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
  $ vox check again.ml 2>&1 | head -1
  again.ml:2:14: V201 loud makes a string with a loop, and Vox can't use that inside of another function yet. Say what is true of each element with [@@vox.ensures_each]
