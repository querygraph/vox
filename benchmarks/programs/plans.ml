(* Compare the actual pooled calls against sequential Iarray.init.
   Both paths retain the full batch until the caller inspects it. *)
open Duals

let size = 1024

let rec plan key depth =
  let odd = key land 1 = 1 in
  if depth = 0 then
    if odd then Send (Some key) else Receive (Some key)
  else
    let l = plan (2 * key + 1) (depth - 1) in
    let r = plan (2 * key) (depth - 1) in
    if odd then Choose (l, r) else Offer (l, r)

let prepare task direct =
  let input = Iarray.init size (fun i -> plan (size + i) 8) in
  match task with
  | 0 ->
      Runner.map input ~direct peer partners (fun output ->
        Iarray.iteri (fun i q ->
          if not (fits (Iarray.get input i) q) then failwith "mismatched plan") output)
  | 1 ->
      Runner.map input ~direct compatible validate (fun output ->
        if not (Iarray.for_all Fun.id output) then failwith "incompatible")
  | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
