type van = { parcels : int; weight : int; heaviest : int option }

let limit = 1000

(* Take each parcel that still fits. *)
let load weights =
  let rec go van = function
    | [] -> van
    | w :: rest ->
      if w <= 0 || w > limit - van.weight then go van rest
      else
        let heaviest = match van.heaviest with Some h when h >= w -> h | _ -> w in
        go { parcels = van.parcels + 1; weight = van.weight + w; heaviest = Some heaviest } rest in
  go { parcels = 0; weight = 0; heaviest = None } weights

let never_too_heavy weights = let van = load weights in 0 <= van.weight && van.weight <= limit
[@@vox.check]

let each_weighs_something weights = let van = load weights in van.parcels <= van.weight
[@@vox.check]

let heaviest_fits weights =
  match load weights with
  | { heaviest = Some h; weight; _ } -> 0 < h && h <= weight
  | { heaviest = None; _ } -> true
[@@vox.check]
