(* Traverse both lists in order. A gap in the output or a missing,
   repeated or reordered value is observable. *)
let size = 1024
let depth = 256

let rec compare_values original output =
  match original, output with
  | [], [] -> true
  | None :: xs, _ -> compare_values xs output
  | Some x :: xs, Some y :: ys -> Int.equal x y && compare_values xs ys
  | _ -> false

let () =
  let inputs = Iarray.init size (fun i ->
    List.init depth (fun j ->
      let k = i * depth + j in
      if k mod 3 = 0 then None else Some k)) in
  let check i =
    let xs = Iarray.get inputs i in
    compare_values xs (Pack.compact xs) in
  Runner.run ~size ~depth ~grain:8 ~failure:"wrong compaction" check
