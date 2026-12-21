(* Each team has its own size. Across the full input there
   are 256 badges per team on average. *)
open Badge

let size = 1024

let team i =
  let count = 1 + 2 * ((53 * i) mod 256) in
  List.init count (fun j ->
    let who = i * 512 + j in
    let role = match who mod 3 with 0 -> Visitor | 1 -> Member | _ -> Operator in
    issue who role (who mod 5 <> 0) (who mod 7 = 0))

let prepare task direct =
  let teams = Iarray.init size team in
  match task with
  | 0 ->
      Runner.map teams ~direct suspend_all Roster.freeze (fun output ->
        Iarray.iteri (fun i xs ->
          List.iter2 (fun before after ->
            if after.owner <> before.owner || not after.frozen then failwith "bad badge")
            (Iarray.get teams i) xs) output)
  | 1 ->
      Runner.map teams ~direct closed Roster.review (fun output ->
        if not (Iarray.for_all Fun.id output) then failwith "bad group")
  | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
