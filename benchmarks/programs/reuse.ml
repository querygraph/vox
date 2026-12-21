(* Compare two scheduler choices against the same direct operation.
   Build and check the independent reference outside the timer. *)
let size = 262_144

let inputs () =
  Iarray.init size (fun i ->
    match i mod 16 with
    | 0 | 1 | 2 -> None
    | 3 -> Some max_int
    | 4 -> Some min_int
    | _ -> Some ((37 * i mod 1009) - 500))

let increment = function
  | None -> None
  | Some n -> if n = max_int then None else Some (n + 1)

let validate item =
  match Batches.bump item with
  | None -> (match item with None -> true | Some n -> n = max_int)
  | Some y -> (match item with None -> false | Some x -> y = x + 1)

let prepare task direct =
  let xs = inputs () in
  let compare one fresh pooled check =
    let loop run () = check (run xs) in
    fun use ->
      if direct then use (loop (fun a -> Iarray.init size (fun i -> one (Iarray.get a i))))
      else if task mod 2 = 0 then use (loop fresh)
      else Aurox.Parallel.with_pool (fun pool -> use (loop (pooled pool))) in
  match task with
  | 0 | 1 ->
      let expected = Iarray.map increment xs in
      compare Batches.bump Batches.batch Batches.repeat (fun output ->
        if Iarray.length output <> size then failwith "length";
        for i = 0 to size - 1 do
          if Iarray.get output i <> Iarray.get expected i then failwith "wrong answer"
        done)
  | 2 | 3 ->
      compare validate Batches.correct Batches.verify_batch (fun output ->
        if Iarray.length output <> size || not (Iarray.for_all Fun.id output) then
          failwith "invalid reading")
  | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
