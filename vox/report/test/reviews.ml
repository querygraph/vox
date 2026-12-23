(* Compare the digest of each public promise with a known one: reviews.exe DIGESTS FOLDER... *)
open Vox_translate
module J = Yojson.Safe.Util

let () =
  let same = ref 0 and wrong = ref 0 in
  let folders = List.tl (List.tl (Array.to_list Sys.argv)) in
  let find name = List.find Sys.file_exists (List.map (fun f -> Filename.concat f (name ^ "/input.json")) folders) in
  let check line =
    match String.split_on_char '\t' line with
    | [ folder; subject; expected ] ->
      let input = Yojson.Safe.from_file (find folder) in
      let got =
        match Vox_report.Review.describe ~file:(J.to_string (J.member "name" input)) ~report:(J.member "report" input) subject with
        | r -> r.digest
        | exception Issue.Found i -> i.message in
      if got = expected then incr same else begin incr wrong; Printf.printf "%s %s\n  expected %s\n  got      %s\n" folder subject expected got end
    | _ -> failwith line in
  In_channel.with_open_bin Sys.argv.(1) In_channel.input_lines |> List.iter check;
  Printf.printf "%d digests the same, %d different\n" !same !wrong;
  if !wrong > 0 then exit 1
