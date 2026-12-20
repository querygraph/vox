(* The trusted caller supplies an immutable ranking and one authorized
   context. A query miss has no facts. Only a hit admitted by Recall
   can project a payload. All three operations must be pure and total. *)
let choose ~ceiling ~project ~reveal row =
  match project row with
  | None -> None
  | Some facts ->
      match Recall.decide ceiling facts with
      | None -> None
      | Some _ -> Some (reveal row)

let search ~limit ~ceiling ~project ~reveal rows =
  Aurox.First.select ~limit (choose ~ceiling ~project ~reveal) rows
