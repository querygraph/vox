Sorting by a key, with a comparison that has a name.

  $ cat > prices.ml <<'EOF'
  > type item = { name : string; price : int }
  > let by_price a b = compare a.price b.price
  > let cheapest items = List.stable_sort by_price items
  > let rec ordered l = match l with a :: (b :: _ as rest) -> a.price <= b.price && ordered rest | _ -> true
  > let in_order items = ordered (cheapest items) [@@vox.check]
  > let all_there items = List.length (cheapest items) = List.length items [@@vox.check]
  > EOF
  $ vox check prices.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

From the largest down, and without duplicates.

  $ cat > numbers.ml <<'EOF'
  > let rec down (l : int list) = match l with a :: (b :: _ as rest) -> a >= b && down rest | _ -> true
  > let rec strict (l : int list) = match l with a :: (b :: _ as rest) -> a < b && strict rest | _ -> true
  > let falls l = down (List.sort (fun a b -> compare b a) l) [@@vox.check]
  > let once l = strict (List.sort_uniq compare l) [@@vox.check]
  > let keeps x (l : int list) = List.mem x (List.sort_uniq compare l) = List.mem x l [@@vox.check]
  > EOF
  $ vox check numbers.ml 2>&1 | head -1 | sed 's/checked [0-9]* claims/checked the claims/'
  Both AnTT kernels checked the claims without axioms.

Removing duplicates can make a list shorter.

  $ echo 'let same (l : int list) = List.length (List.sort_uniq compare l) = List.length l [@@vox.check]' > shorter.ml
  $ vox check shorter.ml 2>&1 | head -1
  shorter.ml:1:27: V110 same with l = [0; 0] fails because the checked property returns false.

Something that may not be an order is refused, and so is a key without a promise about equal elements.

  $ echo 'let f (l : int list) = List.sort (fun a b -> a - b) l' > minus.ml
  $ vox check minus.ml 2>&1 | head -1
  minus.ml:1:34: V201 sort with compare here, as in (fun a b -> compare a.size b.size), because Vox has to know that it is an order
  $ echo 'let f (l : (int * int) list) = List.sort (fun a b -> compare (fst a) (fst b)) l' > key.ml
  $ vox check key.ml 2>&1 | head -1
  key.ml:1:42: V201 use List.stable_sort, because List.sort doesn't promise what happens to two elements that are equal here
  $ echo 'let f l = List.sort compare l' > any.ml
  $ vox check any.ml 2>&1 | head -1
  any.ml:1:21: V201 write the type of the elements, as in (l : int list), because compare also accepts other types
