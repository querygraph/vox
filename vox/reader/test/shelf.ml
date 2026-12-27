(* Every function of [List] that Vox accepts. compare_compiled.ml runs them. *)
let fold_left (x : int) l = List.fold_left (fun a y -> if y < a then y else if a > -100 then a - 1 else a) x l
let fold_right_way (x : int) l = List.fold_left (fun a y -> if a = y then x else y) x l
let map (x : int) l = List.map (fun y -> if y < x then y else 0) l
let filter (x : int) l = List.filter (fun y -> y <> x) l
let filter_map (x : int) l = List.filter_map (fun y -> if y > x then Some (x, y) else None) l
let find_opt (x : int) l = List.find_opt (fun y -> y > x) l
let exists (x : int) l = List.exists (fun y -> y > x) l
let for_all (x : int) l = List.for_all (fun y -> y > x) l
let mem (x : int) l = List.mem x l
let rev (_ : int) (l : int list) = List.rev l
let append (x : int) l = List.append l (x :: l)
let joined (x : int) l = (x :: l) @ l @ [ x ]
let length (_ : int) (l : int list) = List.length l
let pipeline (x : int) l = l |> List.filter (fun y -> y >= x) |> List.rev |> List.map (fun y -> y = x)
let positions (x : int) l =
  let next i = if i < 100 then i + 1 else i in
  let rec go i = function [] -> [] | y :: rest when y = x -> i :: go (next i) rest | _ :: rest -> go (next i) rest in
  go 0 l
let twice (x : int) l =
  let keep l = List.filter (fun y -> y <> x) l in
  keep l @ keep (x :: l)

(* References and loops. [x] is -1, 0 or 1. *)
let assigned x l =
  let r = ref x and seen = 3 in
  if !r < 0 then r := seen else if l <> [] && !r < 100 then (incr r; r := !r * 2);
  let before = !r in
  decr r;
  if before > 0 then before - !r + 1 else !r
let up x (_ : int list) = let all = ref [] in for i = x to 3 do all := i :: !all done; !all
let down x (_ : int list) = let all = ref [] in for i = 2 downto x do all := i :: !all done; !all
let none x (l : int list) = if x > 100 then (0, true) else let r = ref 7 in for i = x + 2 to x do r := i done; (!r, l = [])
let edge x (_ : int list) =
  let r = ref 0 in
  for i = max_int - 1 to max_int do if x > 0 then r := i done;
  for i = min_int + 1 downto min_int do if x < 0 then r := i done;
  !r
let consume (x : int) l =
  let rest = ref l and found = ref false in
  while !rest <> [] && not !found do
    match !rest with [] -> () | y :: more -> if y = x then found := true; rest := more
  done;
  (!rest, !found)
let grid x (_ : int list) =
  let c = ref 0 and last = ref (0, 0) in
  for i = 1 to 3 do
    for j = x to i do if !c < 100 then incr c; last := (i, j) done;
    if !c > 5 then c := !c - 5
  done;
  (!last, !c)
let halves x l =
  let n = ref (50 * (x + 1)) and rounds = ref 0 in
  while !n > 0 do n := !n / 2; if !rounds < 100 then incr rounds done;
  let kept = List.filter (fun y -> y < !rounds) l in
  if kept = [] then (rounds := 0; !rounds) else !rounds + !n
let bound x (l : int list) =
  let n = ref 2 and rounds = ref 0 in
  for _ = x to !n do n := 0; if !rounds < 100 then incr rounds done;
  !rounds + (match l with [] -> !n | y :: _ -> let t = ref y in if y < 0 then t := 5; !t)
let each (x : int) l =
  let seen = ref [] and last = ref x in
  List.iter (fun y ->
    if y <> !last then seen := y :: !seen;
    List.iter (fun z -> if z > y then last := z) l;
    last := if !last = y then x else y) l;
  (!seen, !last)

(* A function sees the reference as it is when it is called. *)
let late x l =
  let r = ref x in
  let get () = !r and add y = y + !r in
  let first = get () in
  r := List.length l;
  let rec count i = if i <= 0 then !r else 1 + count (i - 1) in
  let second = add 1 + count 2 in
  r := 10;
  let sums = List.map (fun y -> y * !r) l in
  let third = count 1 in
  let r = ref 0 in
  r := first + second * 100 + third * 10_000;
  (List.filter (fun y -> y <> !r) sums, !r)
let shadow x l =
  let r = ref x in
  List.iter (fun y ->
    let old = !r in
    let r' = ref (old + y) in
    if !r' > 3 then r' := 0;
    let old = !r' in
    r := old) l;
  let old = !r in
  for old = old to 2 do if old = 1 then r := 9 done;
  !r - old

(* More of [List], and integers. *)
let fold_right (x : int) l = List.fold_right (fun y a -> if y = x then a else if a > 100 then 0 else y - a) l x
let mapi (x : int) l = List.mapi (fun i y -> if y = i then x else i) l
let partition (x : int) l = List.partition (fun y -> y < x) l
let table (l : int list) = List.mapi (fun i y -> (y, i)) l
let concat (x : int) l = List.concat (List.map (fun y -> if y = x then [] else if y > x then [ y; x ] else [ y ]) l)
let flatten (x : int) l = List.flatten [ l; [ x ]; []; l ]
let concat_map (x : int) l = List.concat_map (fun y -> if y = x then [] else if y > x then [ y; x ] else l) l
let sort (x : int) l = List.sort compare (x :: l)
let fast_sort (x : int) l = List.fast_sort (fun a b -> Int.compare b a) (x :: l)
let sort_uniq (x : int) l = List.sort_uniq compare (x :: l)
(* Elements with the same key keep their order. *)
let half y = y / 2
let stable_sort (x : int) l = List.stable_sort (fun a b -> compare (half a) (half b)) (x :: l)
let by_part (x : int) l = List.stable_sort (fun a b -> compare (fst b) (fst a)) ((x, 7) :: table l)
let assoc_opt (x : int) l = List.assoc_opt x (table l)
let mem_assoc (x : int) l = List.mem_assoc x (table l)
let nth_opt x l = if x < 0 then None else List.nth_opt l (x * 2)
let take (x : int) (l : int list) = List.take x l
let drop (x : int) l = List.drop x (x :: l)
let take_while (x : int) l = List.take_while (fun y -> y <> x) l
let drop_while (x : int) l = List.drop_while (fun y -> y <> x) l
let find_map (x : int) l = List.find_map (fun y -> if y > x then Some (y * 2) else None) l
let split (x : int) l = List.split (List.map (fun y -> (y, y = x)) l)
let is_empty (x : int) l = List.is_empty (List.filter (fun y -> y > x) l)
let filteri (x : int) l = List.filteri (fun i y -> y > x && i <> 1) l
let find_index (x : int) l = List.find_index (fun y -> y = x) l
let remove_assoc (x : int) l = List.remove_assoc x (table l)
let equal (x : int) l = List.equal (fun a b -> a = b || a = x) l (List.rev l)
let lengths (x : int) l =
  [ List.compare_lengths l (List.filter (fun y -> y > x) l); List.compare_lengths (List.filter (fun y -> y = x) l) l;
    List.compare_lengths (List.take 1 l) (List.drop 1 l); List.compare_length_with l x; List.compare_length_with l 2 ]
let rev_map (x : int) l = List.rev_map (fun y -> if y > x then x else y) l
let find (x : int) l = List.find (fun y -> y > x) l
let assoc (x : int) l = List.assoc x (List.map (fun y -> (y, y > 0)) l)
let nth (x : int) (l : int list) = List.nth l x
let find_all (x : int) l = List.find_all (fun y -> y <> x) l
let same_option (x : int) l =
  let first = function [] -> None | (y : int) :: _ -> Some y in
  (Option.equal (fun a b -> a <= b) (first l) (if x = 0 then None else Some x), Option.join (Some (first l)))
let combine (x : int) l = List.combine l (List.map (fun y -> y > x) l)
let map2 (x : int) l = List.map2 (fun a b -> if a > b then x else b) l (List.rev l)
let letters (x : int) l =
  (* Those around the first and the last letter, small and large. *)
  let near start n = Char.chr (((n land 7) * 32) + ((start + x) land 31)) in
  List.map (fun c -> Char.code (Char.lowercase_ascii c), Char.uppercase_ascii c = c) (List.concat_map (fun n -> [ near 1 n; near 26 n ]) l)
let words (x : int) l =
  let word n = match n with -1 -> "" | 0 -> "a" | 1 -> "ab" | _ -> "b" in
  let all = List.map word l in
  [ List.mem (word x) all; List.for_all (fun w -> w <> word x) all; all = List.rev all; List.assoc_opt (word x) (List.map (fun w -> w, w = word 1) all) = Some true ]
let small (x : int) l =
  let first = Option.to_list (List.find_opt (fun y -> y > x) l) in
  List.fold_right List.cons first (List.map (fun y -> Bool.to_int (Bool.not (y = x))) (List.filter_map Fun.id [ Some x; None; List.nth_opt l 1 ]))
let order (x : int) l = List.map (fun y -> compare x y) l
let numbers x (l : int list) =
  List.map (fun y -> if y = 0 then min_int + 1 else if y = 1 then max_int - 5 else if y = 2 then -9 + x else 14 + x) l
let bits x l = List.map (fun n -> ((n land 7, 1 land n), (n asr 3, n asr 0), (n / -2, n mod -4))) (numbers x l)
let shifted x (_ : int list) = (if -9 < x && x < 9 then x lsl 5 else 0) + (min_int asr 60)

(* Functions that need each other. The first calls itself in two ways. *)
let rec plus x l = match l with [] -> x | y :: rest -> if y > 3 then minus (x + y) rest else count 3 (x - 1) rest
and minus x = function [] -> - x | y :: rest -> plus (x - y) rest
and count n x l = if n > x then minus x l else plus (x * 2) l

(* All of these call themselves. *)
let rec rise (x, step) l n = match l with [] -> x | y :: rest when y < n -> rise (x + y, step) rest n | _ :: rest -> fall (x, step + 1) rest n
and fall (x, step) l n = match l with [] -> - x | y :: rest when y < n -> fall (x * step, 2) rest n | _ -> swing (x, n) l step
and swing p l = function 0 -> fst p | n when n > 3 -> swing p l (n / 2) | n when n > 0 -> rise (snd p, n) (List.filter (fun y -> y > n) l) (n - 1) | _ -> 7
let climb x l = rise (x, 1) l 2

(* A loop inside others, which knows their ranges and some definitions. *)
let around (x : int) l =
  let n = x + 4 in
  let low = n - 2 in
  let r = ref 0 in
  for i = low to n - 1 do
    for j = i downto low do List.iter (fun y -> if y < n then r := !r + (10 / (n - j)) + low) l done
  done;
  let last = List.length l - 1 in
  for i = 0 to last do r := !r + i done;
  !r
(* The function sees the state before it changes. *)
let fold_left_map (x : int) l = List.fold_left_map (fun a y -> if y > x then (a + y, a) else (a, y - a)) x l
