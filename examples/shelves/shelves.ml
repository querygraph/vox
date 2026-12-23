(* Where does a book belong, and how many do we have? *)

let on_shelf shelf (_ : int) place = 0 <= place && place <= Iarray.length (shelf : int iarray)

let place (shelf : int iarray) (book : int) =
  let low = ref 0 and high = ref (Iarray.length shelf) in
  while !low < !high do
    let middle = !low + (!high - !low) / 2 in
    if Iarray.get shelf middle < book then low := middle + 1 else high := middle
  done;
  !low
[@@vox.ensures on_shelf]

let copies (shelf : int iarray) (book : int) =
  let count = ref 0 in
  for i = place shelf book to Iarray.length shelf - 1 do
    if Iarray.get shelf i = book then incr count
  done;
  !count

let newest books =
  let latest = ref 0 in
  List.iter (fun year -> if year > !latest then latest := year) books;
  !latest

(* Two bookends hold each shelf that isn't empty. *)
let paired (_ : int list) full ends = 0 <= full && full <= 1000 && ends = 2 * full

let bookends shelves =
  let full = ref 0 and ends = ref 0 in
  List.iter (fun books -> if books > 0 && !full < 1000 then begin incr full; ends := !ends + 2 end) shelves;
  assert (!ends = 2 * !full);
  !ends
[@@vox.invariant paired]
