let rec compact = function
  | [] -> []
  | None :: rest -> compact rest
  | Some x :: rest -> Some x :: compact rest

let rec ready = function
  | [] -> true
  | None :: _ -> false
  | Some _ :: rest -> ready rest

let full xs = ready (compact xs)

let rec contents = function
  | [] -> []
  | None :: rest -> contents rest
  | Some x :: rest -> x :: contents rest
