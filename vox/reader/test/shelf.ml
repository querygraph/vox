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
