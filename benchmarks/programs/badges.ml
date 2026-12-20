(* Every input list contains duplicates, all three roles and
   independent current and frozen flags. Check the full result. *)
open Badge

let size = 1024
let depth = 256

let make i =
  let role = match i mod 3 with 0 -> Visitor | 1 -> Member | _ -> Operator in
  issue (i mod 17) role (i land 1 <> 0) (i land 2 <> 0)

let () =
  let inputs = Iarray.init size (fun i ->
    List.init depth (fun j -> make (i * depth + j))) in
  let compare i =
    let before = Iarray.get inputs i in
    let after = suspend_all before in
    List.for_all2 (fun a b ->
      a.owner = b.owner && a.current = b.current && a.role = b.role
      && b.frozen && not (admitted b)) before after in
  let check = match Sys.argv.(3) with
    | "all" -> compare
    | "closed" -> (fun i -> closed (Iarray.get inputs i))
    | _ -> invalid_arg "expected all or closed" in
  Runner.run ~size ~depth ~grain:8 ~failure:"wrong badge" check
