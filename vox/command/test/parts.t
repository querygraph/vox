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

Find a place, or leave elements out.

  $ cat > place.ml <<'EOF'
  > let fewer p (l : int list) = List.length (List.filteri p l) <= List.length l [@@vox.check]
  > let less k (l : (int * int) list) = List.length (List.remove_assoc k l) <= List.length l [@@vox.check]
  > let place x (l : int list) = match List.find_index (fun y -> y = x) l with
  >   | Some i -> i >= 0
  >   | None -> not (List.mem x l) [@@vox.check]
  > let same (l : int list) = List.fold_right List.cons l [] = l && List.map Fun.id l = l [@@vox.check]
  > let one (o : int option) = List.length (Option.to_list o) <= 1 [@@vox.check]
  > let bit b = Bool.to_int (Bool.not b) = 1 - Bool.to_int b [@@vox.check]
  > EOF
  $ vox check place.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

This is true, but Vox has no proof. It must not blame the program for a guess of its own.

  $ cat > found.ml <<'EOF'
  > let rec index x i (l : int list) = match l with
  >   | [] -> None
  >   | y :: rest -> if y = x then Some i else index x (if i < max_int then i + 1 else i) rest
  > let found x l = match index x 0 l with
  >   | Some i -> List.nth_opt l (if i < 0 then 0 else i) = Some x
  >   | None -> true [@@vox.check]
  > EOF
  $ vox check found.ml 2>&1 | head -1 | cut -d. -f1-2
  found.ml:4:17: V302 found needs a proof of a true result on this path
