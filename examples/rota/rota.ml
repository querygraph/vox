(* Who opens the shop, and what if nobody does? *)

exception Closed

type person = { name : string; hours : int }

let staffed rota = match rota with [] -> false | _ :: _ -> true

let opener rota = match rota with [] -> raise Closed | person :: _ -> person
[@@vox.requires staffed]

let hours rota = if staffed rota then (opener rota).hours else 0

(* 0 is the first Monday. *)
let shift day =
  if day < 0 then 0
  else match day mod 7 with
    | 0 | 1 | 2 | 3 | 4 -> 8
    | 5 -> 6
    | 6 -> 4
    | _ -> failwith "no such day"
