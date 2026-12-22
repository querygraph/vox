(* Both inputs force a scan to the last cell. Only admission
   should construct the result. Inspect every returned reading. *)
let size = 1024 and width = 256

let reading i j = (i * width + j) - size * width / 2

let () =
  let task = int_of_string Sys.argv.(3) in
  if task <> 0 && task <> 1 then invalid_arg "unknown input";
  let batches = Iarray.init size (fun i ->
    Iarray.init width (fun j ->
      if task = 1 && j = width - 1 then None else Some (reading i j))) in
  let check i =
    match Intake.collect (Iarray.get batches i) with
    | None -> task = 1
    | Some a ->
        let rec same j =
          j = width || (Iarray.get a j = reading i j && same (j + 1)) in
        task = 0 && Iarray.length a = width && same 0 in
  Runner.run ~size ~depth:task ~grain:8 ~failure:"validated result" check
