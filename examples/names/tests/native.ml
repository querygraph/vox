(* Compare every function with a simple version, for all bytes and many short strings. *)
open Name

let is_letter c = String.contains "abcdefghijklmnopqrstuvwxyz_" c
let is_digit c = String.contains "0123456789" c

let bytes = List.init 256 Char.chr
let some = [ '\000'; '/'; '0'; '9'; ':'; '^'; '_'; '`'; 'a'; 'e'; 'l'; 't'; 'z'; '{'; '\255' ]

let rec strings n =
  if n = 0 then [ "" ]
  else "" :: List.concat_map (fun rest -> List.map (fun c -> String.make 1 c ^ rest) some) (strings (n - 1))

let count s = List.length (List.filter is_digit (List.of_seq (String.to_seq s)))

let check s =
  let each c = is_letter c || is_digit c in
  let first = s <> "" && is_letter s.[0] in
  assert (clean s = List.for_all each (List.of_seq (String.to_seq s)));
  assert (starts s = first);
  if first then assert (initial s = s.[0]);
  assert (keyword s = List.mem s [ "let"; "in"; "if" ]);
  assert (valid s = (first && not (List.mem s [ "let"; "in"; "if" ])));
  assert (digits s = count s);
  List.iter (fun i -> assert (allowed s i = (i >= 0 && i < String.length s && each s.[i]))) [ min_int; -1; 0; 1; 3; max_int ]

let () =
  let one c =
    assert (letter c = is_letter c);
    assert (digit c = is_digit c);
    assert (value c = if is_digit c then int_of_string (String.make 1 c) else 0) in
  List.iter one bytes;
  let strings = List.sort_uniq compare ([ "let"; "in"; "if"; "lets"; "i"; String.make 1000 '7' ] @ strings 3) in
  List.iter check strings;
  Printf.printf "%d bytes and %d strings passed\n" (List.length bytes) (List.length strings)
