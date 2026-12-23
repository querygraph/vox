(* Every function of [List] that Vox accepts. compare_lists.ml runs them. *)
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
