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
  let compare one pooled check =
    let loop run () =
      let result = run input in
      if Iarray.length result <> size then failwith "length";
      check result in
    fun use ->
      if direct then use (loop (fun xs -> Iarray.init size (fun i -> one (Iarray.get xs i))))
      else Aurox.Parallel.with_pool (fun pool -> use (loop (pooled pool))) in
  match task with
  | 0 ->
      compare peer partners (fun output ->
        Iarray.iteri (fun i q ->
          if not (fits (Iarray.get input i) q) then failwith "mismatched plan") output)
  | 1 ->
      compare compatible validate (fun output ->
        if not (Iarray.for_all Fun.id output) then failwith "incompatible")
  | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
