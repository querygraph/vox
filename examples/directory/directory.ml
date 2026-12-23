(* Who is calling? Find a number in a list that is sorted by number. *)

type entry = { number : int; name : string }

(* The part of the list that is left. *)
let part_of book (_ : int) low high =
  0 <= low && low <= high && high <= Iarray.length book

let answers book number (_ : int) (_ : int) found =
  match found with
  | Some i -> 0 <= i && i < Iarray.length book && (Iarray.get book i).number = number
  | None -> true

let rec search book number low high =
  if low = high then None
  else
    let middle = low + (high - low) / 2 in
    let entry = Iarray.get book middle in
    if entry.number = number then Some middle
    else if entry.number < number then search book number (middle + 1) high
    else search book number low middle
[@@vox.requires part_of] [@@vox.ensures answers]

let caller book number =
  match search book number 0 (Iarray.length book) with
  | Some i -> (Iarray.get book i).name
  | None -> "Unknown"
