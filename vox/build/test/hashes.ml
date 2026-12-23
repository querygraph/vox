(* Known answers for every length around the blocks of 64 bytes, and for a file read in parts. *)
let () =
  let text n = String.init n (fun i -> Char.chr ((i * 7) mod 251)) in
  let wrong = ref 0 in
  let check what expected got = if expected <> got then begin incr wrong; Printf.printf "%s\n  expected %s\n  got      %s\n" what expected got end in
  let known l = match Scanf.sscanf_opt l "%d %s" (fun n h -> n, h) with Some k -> k | None -> failwith l in
  let cases = List.map known (In_channel.with_open_bin Sys.argv.(1) In_channel.input_lines) in
  let one (n, expected) =
    check (string_of_int n) expected (Vox_system.Sha256.string (text n));
    let path = Filename.temp_file "vox" "" in
    Out_channel.with_open_bin path (fun out -> output_string out (text n));
    check ("a file of " ^ string_of_int n) expected (Vox_system.Sha256.file path);
    Sys.remove path in
  List.iter one cases;
  Printf.printf "%d hashes, %d different\n" (2 * List.length cases) !wrong;
  if !wrong > 0 then exit 1
