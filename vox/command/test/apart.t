Lists of lists, and a property about plain data next to one that counts.

  $ cat > tags.ml <<'EOF'
  > let twice l = List.concat_map (fun x -> [ x; x ]) l
  > let some (l : int list list) = List.length (List.concat l) >= 0 [@@vox.check]
  > let parts (a : int list list) b = List.concat (a @ b) = List.concat a @ List.flatten b [@@vox.check]
  > let both (a : int list) b = twice (a @ b) = twice a @ twice b [@@vox.check]
  > EOF
  $ vox check tags.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

Setting a property apart doesn't make a wrong one pass.

  $ cat > wrong.ml <<'EOF'
  > let some (l : int list) = List.length (List.rev l) >= 0 [@@vox.check]
  > let order (a : int list) b = List.rev (a @ b) = List.rev a @ List.rev b [@@vox.check]
  > EOF
  $ vox check wrong.ml 2>&1 | head -1
  wrong.ml:2:30: V110 order with a = [1], b = [0] fails because the checked property returns false.
