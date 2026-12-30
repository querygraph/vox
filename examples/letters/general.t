Laws about any list help a property about lists of integers

  $ cat > general.ml <<'EOF'
  > let rec take (n : int) l = match l with x :: rest when n > 0 -> x :: take (n - 1) rest | _ -> []
  > let rec drop (n : int) l = match l with _ :: rest when n > 0 -> drop (n - 1) rest | _ -> l
  > let joined (a : 'a list) b = List.length (a @ b) = List.length a + List.length b [@@vox.check]
  > let parts n (l : 'a list) = List.length (take n l) + List.length (drop n l) = List.length l [@@vox.check]
  > let rec split l = match l with [] | [ _ ] -> l | _ -> let half = List.length l / 2 in split (take half l) @ split (drop half l)
  > let same (l : int list) = List.length (split l) = List.length l [@@vox.check]
  > EOF
  $ vox check general.ml | head -1
  Both AnTT kernels checked 27 claims without axioms.

A law about lists of integers says nothing about any list, and the message is about the property

  $ cat > mixed.ml <<'EOF'
  > let rec take (n : int) l = match l with x :: rest when n > 0 -> x :: take (n - 1) rest | _ -> []
  > let rec drop (n : int) l = match l with _ :: rest when n > 0 -> drop (n - 1) rest | _ -> l
  > let rec merge (a : int list) b = match a, b with [], l | l, [] -> l | x :: r, y :: s -> if x <= y then x :: merge r b else y :: merge a s
  > let merged a b = List.length (merge a b) = List.length a + List.length b [@@vox.check]
  > let parts n (l : int list) = List.length (take n l) + List.length (drop n l) = List.length l [@@vox.check]
  > let given n l a b = List.length a <> List.length (take n l) || List.length b <> List.length (drop n l) || List.length (merge a b) = List.length l [@@vox.check]
  > EOF
  $ vox check mixed.ml 2>&1 | head -1 | cut -d. -f1-2
  mixed.ml:6:21: V302 given needs a proof of a true result on this path
  $ sed 's/parts n (l : int list)/parts n l/' mixed.ml > general.ml; vox check general.ml | head -1
  Both AnTT kernels checked 10 claims without axioms.

Those that help one function are a part of its check

  $ vox check general.ml --only given | grep given
       6  given  property by Vox
  General selects given. Checked source includes take, drop, merge, merged, parts, given.
