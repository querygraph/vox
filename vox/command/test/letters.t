Functions of String that look for a character or repeat one.

  $ cat > mask.ml <<'EOF'
  > let mask s = String.make (String.length s) '*'
  > let same s = String.length (mask s) = String.length s [@@vox.check]
  > let short (a : string) (b : string) = String.length a <= 1000 && String.length b <= 1000
  > let joined a b = mask (a ^ b) = mask a ^ mask b [@@vox.requires short] [@@vox.check]
  > let hidden s = String.for_all (fun c -> c = '*') (mask s) [@@vox.check]
  > EOF
  $ vox check mask.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 24 claims without axioms.
  mask.ml
       1  mask  safety by Vox
       2  same  property by Vox
       3  short  safety by Vox
       4  joined  contract by Vox
       5  hidden  property by Vox
  joined requires short

An address has a user in front of the first @.

  $ cat > address.ml <<'EOF'
  > let user s = match String.index_opt s '@' with Some i -> String.sub s 0 i | None -> s
  > let shorter s = String.length (user s) <= String.length s [@@vox.check]
  > let at s = match String.index_opt s '@' with Some i -> s.[i] = '@' | None -> true [@@vox.check]
  > let agrees s = (match String.index_opt s '@' with Some _ -> true | None -> false) = String.contains s '@' [@@vox.check]
  > EOF
  $ vox check address.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 16 claims without axioms.
  address.ml
       1  user  safety by Vox
       2  shorter  property by Vox
       3  at  property by Vox
       4  agrees  property by Vox

A character that both strings have, or one of them.

  $ cat > both.ml <<'EOF'
  > let short (a : string) (b : string) = String.length a <= 1000 && String.length b <= 1000
  > let is_path s = String.contains s '/'
  > let joined a b = is_path (a ^ b) = (is_path a || is_path b) [@@vox.requires short] [@@vox.check]
  > EOF
  $ vox check both.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 8 claims without axioms.
  both.ml
       1  short  safety by Vox
       2  is_path  safety by Vox
       3  joined  contract by Vox
  joined requires short

The new string can only be as long as another one. A test for a character can fail.

  $ cat > line.ml <<'EOF'
  > let line n = String.make n '-'
  > EOF
  $ vox check line.ml 2>&1 | head -1
  line.ml:1:26: V201 take the length of an array or a string, as in String.length s. No other length works here yet
  $ cat > slash.ml <<'EOF'
  > let slash s = String.contains s '/' [@@vox.check]
  > EOF
  $ vox check slash.ml 2>&1 | head -1
  slash.ml:1:15: V110 slash with s = "" fails because the checked property returns false.
