let ready = function [] -> false | _ :: _ -> true

let supplied (xs : 'a list) = function
  | None -> false
  | Some (_ : 'a) -> ready xs

let first = function
  | [] -> None
  | x :: _ -> Some x

let peek xs =
  if ready xs then first xs else None

let safe xs =
  not (ready xs) || supplied xs (first xs)

let rec map f = function
  | [] -> []
  | x :: xs -> f x :: map f xs

let heads queues = map peek queues

let rec suffixes = function
  | [] -> []
  | x :: xs -> first (x :: xs) :: suffixes xs

let wrap x = Some x
