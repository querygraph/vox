let () =
  let jobs = ref (Domain.recommended_domain_count ()) in
  let grain = ref 65536 and pooled = ref false and path = ref None in
  let usage = "frequencies [-j domains] [-g bytes] [--pooled] [file]" in
  let file name = match !path with
    | None -> path := Some name
    | Some _ -> raise (Arg.Bad "expected at most one input file") in
  Arg.parse ["-j",Arg.Set_int jobs,"maximum domains";
             "-g",Arg.Set_int grain,"bytes per range";
             "--pooled",Arg.Set pooled,"use the pool"] file usage;
  if !jobs < 1 || !grain < 1 then begin
    prerr_endline "expected positive jobs and grain";
    exit 2
  end;
  let input = match !path with
    | None -> In_channel.input_all stdin
    | Some name -> In_channel.with_open_bin name In_channel.input_all in
  let open Aurox.Histogram in
  let count = if !pooled then Pooled.count else Fresh.count in
  Iarray.iteri (fun key n -> if n > 0 then Printf.printf "%02x\t%d\n" key n)
    (count ~jobs:!jobs ~grain:!grain input)
