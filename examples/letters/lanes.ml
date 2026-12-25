type car = { plate : int; electric : bool }

(* Two lanes become one, and the cars take turns. *)
let rec zipper left right =
  match left with
  | [] -> right
  | car :: rest -> car :: zipper right rest

let every_car left right =
  List.length (zipper left right) = List.length left + List.length right
[@@vox.check]

let same_cars (car : car) left right =
  List.mem car (zipper left right) = (List.mem car left || List.mem car right)
[@@vox.check]

let electric cars = List.for_all (fun car -> car.electric) cars

let only_electric left right =
  electric (zipper left right) = (electric left && electric right)
[@@vox.check]

(* The digits of a number, the last one first. *)
let rec digits n = if n < 10 then [ n ] else (n mod 10) :: digits (n / 10)

let one_digit_each n =
  n < 0 || List.for_all (fun d -> 0 <= d && d < 10) (digits n) [@@vox.check]
