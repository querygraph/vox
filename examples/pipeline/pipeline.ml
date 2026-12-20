let rec map f = function
  | [] -> []
  | x :: xs -> f x :: map f xs

let rec same_length xs ys =
  match xs with
  | [] -> (match ys with [] -> true | _ :: _ -> false)
  | _ :: xs ->
      (match ys with [] -> false | _ :: ys -> same_length xs ys)

let keeps_length f xs = same_length xs (map f xs)

let twice f g xs = map g (map f xs)

let once f g xs = map (fun x -> g (f x)) xs

let invert x = not x

let inverted xs = map invert xs

let defaults d xs = map (function None -> d | Some x -> x) xs
