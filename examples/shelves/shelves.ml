(* Where does a book belong, and how many do we have? *)

(* Before each round, the place is somewhere from [low] to [high]. *)
let between shelf (_ : int) low high = 0 <= low && low <= high && high <= Iarray.length (shelf : int iarray)
let on_shelf shelf (_ : int) place = 0 <= place && place <= Iarray.length (shelf : int iarray)

let place (shelf : int iarray) (book : int) =
  let low = ref 0 and high = ref (Iarray.length shelf) in
  while !low < !high do
    let middle = !low + (!high - !low) / 2 in
    if Iarray.get shelf middle < book then low := middle + 1 else high := middle
  done;
  !low
[@@vox.invariant between] [@@vox.ensures on_shelf]

let counting (_ : int iarray) (_ : int) i count = 0 <= i && 0 <= count

let copies (shelf : int iarray) (book : int) =
  let count = ref 0 in
  for i = place shelf book to Iarray.length shelf - 1 do
    if Iarray.get shelf i = book && !count < 1000 then incr count
  done;
  !count
[@@vox.invariant counting]

let newest books =
  let latest = ref 0 in
  List.iter (fun year -> if year > !latest then latest := year) books;
  !latest
