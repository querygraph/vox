type seats = Empty | Seat of seats * int * seats

(* Smaller numbers are on the left. *)
let rec reserve (n : int) = function
  | Empty -> Seat (Empty, n, Empty)
  | Seat (left, m, right) ->
    if n < m then Seat (reserve n left, m, right)
    else if n > m then Seat (left, m, reserve n right)
    else Seat (left, m, right)

(* This looks on one side only, so it relies on the order. *)
let rec taken (n : int) = function
  | Empty -> false
  | Seat (left, m, right) -> if n < m then taken n left else if n > m then taken n right else true

let rec below (n : int) = function
  | Empty -> true
  | Seat (left, m, right) -> m < n && below n left && below n right

let rec above (n : int) = function
  | Empty -> true
  | Seat (left, m, right) -> n < m && above n left && above n right

let rec ordered = function
  | Empty -> true
  | Seat (left, m, right) -> below m left && above m right && ordered left && ordered right

(* What the order needs to know about one more seat. *)
let still_below n m seats = if n < m && below m seats then below m (reserve n seats) else true
[@@vox.check]

let still_above n m seats = if m < n && above m seats then above m (reserve n seats) else true
[@@vox.check]

(* The rules. *)
let stays_ordered n seats = if ordered seats then ordered (reserve n seats) else true
[@@vox.check]

let is_taken n seats = taken n (reserve n seats)
[@@vox.check]

let others_stay n m seats = n = m || taken m (reserve n seats) = taken m seats
[@@vox.check]
