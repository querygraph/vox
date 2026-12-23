type key = Name | Email | Password

type json =
  | Null
  | Bool of bool
  | Number of int
  | List of json list
  | Object of (key * json) list

(* Remove every password, however deep it is. *)
let rec redact = function
  | List items -> List (List.map redact items)
  | Object fields -> Object (List.map (fun (key, value) -> if key = Password then key, Null else key, redact value) fields)
  | other -> other

let rec clean = function
  | List items -> List.for_all clean items
  | Object fields -> List.for_all (fun (key, value) -> if key = Password then value = Null else clean value) fields
  | _ -> true

let hidden json = clean (redact json)
[@@vox.check]

let once_is_enough json = redact (redact json) = redact json
[@@vox.check]
