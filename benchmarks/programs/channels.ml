(* Every channel has a primary reading and a fallback. Compare the
   chosen payload as well as availability against a direct match. *)
open Channel

let size = 1024
let depth = 256

let make x =
  match x mod 4 with
  | 0 -> Missing
  | 1 -> Conflict (x, x + 1)
  | _ -> Reading x

let choose = function
  | Reading a, _ -> Some a
  | _, Reading b -> Some b
  | _ -> None

let () =
  let inputs = Iarray.init size (fun i ->
    List.init depth (fun j ->
      let k = i * depth + j in
      make k, make (k / 4))) in
  let check i =
    List.for_all (fun ((first, second) as pair) ->
      prefer (value first) (value second) = choose pair)
      (Iarray.get inputs i) in
  Runner.run ~size ~depth ~grain:8 ~failure:"wrong reading" check
