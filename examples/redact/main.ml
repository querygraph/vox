open Redact

let rec print = function
  | Null -> "null"
  | Bool b -> string_of_bool b
  | Number n -> string_of_int n
  | List items -> "[" ^ String.concat ", " (List.map print items) ^ "]"
  | Object fields -> "{" ^ String.concat ", " (List.map field fields) ^ "}"

and field (key, value) =
  let name = match key with Name -> "name" | Email -> "email" | Password -> "password" in
  Printf.sprintf "\"%s\": %s" name (print value)

let () =
  let user id = Object [ Name, Number id; Password, Number 1234 ] in
  print_endline (print (redact (List [ user 1; Object [ Email, List [ user 2 ] ] ])))
