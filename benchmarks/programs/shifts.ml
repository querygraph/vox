(* The first match is late, early or absent. Both traversals get
   the same immutable queues. Check the selected ticket on every run. *)
open Shift

let size = 1024
let depth = 256

let target i = if i mod 8 = 0 then depth else i mod 128

let candidate i j =
  let n = i * depth + j in
  let wanted = target i in
  let allowed = j >= wanted in
  if j mod 5 = 4 && j <> wanted then Vacant
  else if j land 1 = 0 then Desk (n, allowed)
  else Field (allowed, n)

let () =
  let next = match Sys.argv.(3) with
    | "scan" -> scan
    | "collect" -> all
    | _ -> invalid_arg "expected scan or collect" in
  let jobs = Iarray.init size (fun i -> List.init depth (candidate i)) in
  let check i =
    let j = target i in
    match next (Iarray.get jobs i) with
    | None -> j = depth
    | Some n -> j < depth && n = i * depth + j in
  Runner.run ~size ~depth ~grain:8 ~failure:"wrong first ticket" check
