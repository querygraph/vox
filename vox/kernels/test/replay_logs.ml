(* Read recorded logs of the kernels, most of them altered, and compare each verdict. *)
module J = Yojson.Safe.Util

let () =
  let same = ref 0 and wrong = ref 0 in
  let run line =
    let j = Yojson.Safe.from_string line in
    let claims = List.map J.to_string (J.to_list (J.member "claims" j)) and log = J.to_string (J.member "log" j) in
    let check case =
      (* Replace the text at a place in the log. *)
      let at = J.to_int (J.member "at" case) and length = J.to_int (J.member "length" case) in
      let text = String.sub log 0 at ^ J.to_string (J.member "text" case) ^ Str.string_after log (at + length) in
      let got =
        match Vox_kernels.Log.read ~claims text with
        | { statements; dependencies; _ } ->
          let sorted l = List.sort compare l in
          `Assoc [ "statements", `Assoc (List.map (fun (n, s) -> n, `String s) (sorted statements));
                   "dependencies", `Assoc (List.map (fun (n, i) -> n, `Int i) (sorted dependencies)) ]
        | exception Failure message -> `String message in
      let got = match got with `String _ -> got | json -> `String (Digest.to_hex (Digest.string (Yojson.Safe.to_string json))) in
      if got = J.member "verdict" case then incr same
      else begin
        incr wrong;
        if !wrong < 10 then
          Printf.printf "%S for %S\n  expected %s\n  got      %s\n" (J.to_string (J.member "text" case)) (String.sub log at length)
            (Yojson.Safe.to_string (J.member "verdict" case)) (Yojson.Safe.to_string got)
      end in
    List.iter check (J.to_list (J.member "cases" j)) in
  In_channel.with_open_bin Sys.argv.(1) In_channel.input_lines |> List.iter run;
  Printf.printf "%d logs the same, %d different\n" !same !wrong;
  if !wrong > 0 then exit 1
