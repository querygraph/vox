The first elements of a list and the others make the whole, and so do all its parts.

  $ cat > chunks.ml <<'EOF'
  > let both n (l : int list) = List.take n l @ List.drop n l = l [@@vox.check]
  > let short n (l : int list) = n < 0 || List.length (List.take n l) <= n [@@vox.check]
  > let rec chunks n (l : int list) = match l with
  >   | [] -> []
  >   | _ -> if n < 1 then [] else List.take n l :: chunks n (List.drop n l)
  > let whole n l = n < 1 || List.concat (chunks n l) = l [@@vox.check]
  > EOF
  $ vox check chunks.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

Stop at the first element that fails a test.

  $ cat > while.ml <<'EOF'
  > let both p (l : int list) = List.take_while p l @ List.drop_while p l = l [@@vox.check]
  > let small (l : int list) = List.for_all (fun x -> x < 10) (List.take_while (fun x -> x < 10) l) [@@vox.check]
  > let first (l : int list) = List.find_map (fun x -> if x > 3 then Some (x - 1) else None) l
  > let big l = match first l with Some y -> y >= 3 | None -> true [@@vox.check]
  > let sides (l : (int * char) list) = let a, b = List.split l in List.length a = List.length b [@@vox.check]
  > let empty (l : int list) = List.is_empty l = (l = []) [@@vox.check]
  > EOF
  $ vox check while.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

A list can be too short.

  $ echo 'let all n (l : int list) = List.length (List.take n l) = n [@@vox.check]' > all.ml
  $ vox check all.ml 2>&1 | head -1
  all.ml:1:28: V110 all with n = 1, l = [] fails because the checked property returns false.
