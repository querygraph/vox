(* Output vocabulary of the typed reader. Only the six JSON constructors
   below cross this boundary. Source locations and strings are UTF-8. *)
type t = [
  | `Null | `Bool of bool | `Int of int | `String of string
  | `List of t list | `Assoc of (string * t) list ]

let quote out s =
  output_char out '"';
  let start = ref 0 in
  let flush i = output_substring out s !start (i - !start) in
  String.iteri (fun i c ->
    if c = '"' || c = '\\' || c < ' ' then (
      flush i;
      (match c with
       | '"' | '\\' -> output_char out '\\'; output_char out c
       | _ -> Printf.fprintf out "\\u%04x" (Char.code c));
      start := i + 1)) s;
  flush (String.length s);
  output_char out '"'

let to_channel out data =
  let char = output_char out in
  let sequence left right write items =
    char left;
    List.iteri (fun i item ->
      if i > 0 then char ',';
      write item) items;
    char right
  in
  let rec write (value : t) = match value with
    | `Null -> output_string out "null"
    | `Bool b -> output_string out (string_of_bool b)
    | `Int i -> output_string out (string_of_int i)
    | `String s -> quote out s
    | `List values -> sequence '[' ']' write values
    | `Assoc fields ->
        sequence '{' '}' (fun (k,v) -> quote out k; char ':'; write v) fields
  in write data
