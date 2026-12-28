A search or a fold can be used inside of another expression, and in a claim about another function.

  $ cat > dashes.ml <<'EOF'
  > let has_dash s = String.exists (fun c -> c = '-') s
  > let kind s = if has_dash s then "long" else "short"
  > let here s i = i < 0 || i >= String.length s || s.[i] <> '-' || has_dash s [@@vox.check]
  > let short (a : string) (b : string) = String.length a <= 1000 && String.length b <= 1000
  > let joined a b = has_dash (a ^ b) = (has_dash a || has_dash b) [@@vox.requires short] [@@vox.check]
  > EOF
  $ vox check dashes.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 11 claims without axioms.
  dashes.ml
       1  has_dash  safety by Vox
       2  kind  safety by Vox
       3  here  property by Vox
       4  short  safety by Vox
       5  joined  contract by Vox
  joined requires short
  $ cat > loud.ml <<'EOF'
  > let is_small c = c >= 'a' && c <= 'z'
  > let loud s = String.map Char.uppercase_ascii s
  > let none s = String.for_all (fun c -> not (is_small c)) (loud s) [@@vox.check]
  > let is_word s = s <> "" && String.for_all is_small s
  > let words l = List.filter is_word l
  > let kept l = List.for_all is_word (words l) [@@vox.check]
  > EOF
  $ vox check loud.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 13 claims without axioms.
  loud.ml
       1  is_small  safety by Vox
       2  loud  safety by Vox
       3  none  property by Vox
       4  is_word  safety by Vox
       5  words  safety by Vox
       6  kept  property by Vox

A search for a position knows that the position is in the array.

  $ cat > places.ml <<'EOF'
  > let place (a : int iarray) x = match Iarray.find_index (fun y -> y = x) a with Some i -> i | None -> -1
  > let right a x = let i = place a x in i = -1 || Iarray.get a i = x [@@vox.check]
  > let item (a : int iarray) limit = match Iarray.find_opt (fun y -> y > limit) a with Some y -> y | None -> limit
  > let more a limit = item a limit >= limit [@@vox.check]
  > let clipped (a : int iarray) = min 100 (Iarray.fold_left max 0 a)
  > let least a = clipped a >= 0 && clipped a <= 100 [@@vox.check]
  > EOF
  $ vox check places.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 15 claims without axioms.
  places.ml
       1  place  safety by Vox
       2  right  property by Vox
       3  item  safety by Vox
       4  more  property by Vox
       5  clipped  safety by Vox
       6  least  property by Vox

What is wrong still gets an example.

  $ cat > small.ml <<'EOF'
  > let small (a : int iarray) = Iarray.for_all (fun x -> x < 5) a [@@vox.check]
  > EOF
  $ vox check small.ml 2>&1 | head -1
  small.ml:1:30: V110 small with a = [: 4; -4; 5 :] fails because the checked property returns false.
  $ cat > twice.ml <<'EOF'
  > let twice (a : int iarray) = 2 * Iarray.fold_left (+) 0 a
  > EOF
  $ vox check twice.ml 2>&1 | head -1 | grep -o 'V[0-9]* twice'
  V110 twice

A message calls the search by the name of the author's function.

  $ cat > swapped.ml <<'EOF'
  > let has_dash s = String.exists (fun c -> c = '-') s
  > let joined a b = has_dash (a ^ b) = has_dash (b ^ a) [@@vox.check]
  > EOF
  $ vox check swapped.ml 2>&1 | head -1
  swapped.ml:2:18: V302 joined needs a proof of a true result on this path. Vox knows too little about the search in has_dash. A simpler property of it in front of this one may help. Use vox model swapped.ml --goal joined for a template.

The claim can say which strings it is about.

  $ cat > bytes.ml <<'EOF'
  > let short (a : string) (b : string) = String.length a <= 1000 && String.length b <= 1000
  > let small (a : string) (b : string) = String.for_all (fun c -> c >= '\000') (a ^ b) [@@vox.requires short] [@@vox.check]
  > EOF
  $ vox check bytes.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 8 claims without axioms.
  bytes.ml
       1  short  safety by Vox
       2  small  contract by Vox
  small requires short
