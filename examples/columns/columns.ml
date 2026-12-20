let rec same_length xs ys =
  match xs with
  | [] -> (match ys with [] -> true | _ :: _ -> false)
  | _ :: xs ->
      (match ys with [] -> false | _ :: ys -> same_length xs ys)

let aligned (rows : ('a * 'b) list) ((keys, values) : 'a list * 'b list) =
  same_length rows keys && same_length rows values

let rec split = function
  | [] -> [], []
  | (key, value) :: rows ->
      let keys, values = split rows in
      key :: keys, value :: values

let rec join keys values =
  match keys with
  | [] -> []
  | key :: keys ->
      (match values with
       | [] -> []
       | value :: values -> (key, value) :: join keys values)
