Change the case of a character, and make one from its code.

  $ cat > keys.ml <<'EOF'
  > type key = { letter : char; shift : bool }
  > let show k = if k.shift then { k with letter = Char.uppercase_ascii k.letter } else k
  > let twice k = show (show k) = show k [@@vox.check]
  > let small c = Char.lowercase_ascii c < 'A' || Char.lowercase_ascii c > 'Z' [@@vox.check]
  > let digit n = if 0 <= n && n < 10 then Char.chr (n + Char.code '0') else '?'
  > let back n = n < 0 || n > 9 || Char.code (digit n) - Char.code '0' = n [@@vox.check]
  > let shout (l : char list) = List.map Char.uppercase_ascii l
  > let once l = shout (shout l) = shout l [@@vox.check]
  > EOF
  $ vox check keys.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

A number can be too large for a character, and not every character comes back.

  $ echo 'let any n = Char.chr n' > any.ml
  $ vox check any.ml 2>&1 | head -1
  any.ml:1:13: V110 any with n = 256 fails because it raises Invalid_argument.
  $ echo 'let same c = Char.lowercase_ascii (Char.uppercase_ascii c) = c [@@vox.check]' > same.ml
  $ vox check same.ml 2>&1 | head -1
  same.ml:1:14: V110 same with c = 'A' fails because the checked property returns false.
