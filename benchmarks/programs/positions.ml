(* Keep the oracle out of the measured loop. Use 64-bit arithmetic
   so successors and predecessors of both endpoints are exact. *)
type case = { i : int; up : int; down : int; wrap : int }

let size = 262_144
let lengths = 128

let position = function
  | 0 -> min_int
  | 1 -> min_int + 1
  | 2 -> max_int - 1
  | 3 -> max_int
  | j -> j - 64

let expectation j =
  let i = position j in
  let next = Int64.succ (Int64.of_int i) in
  let previous = Int64.pred (Int64.of_int i) in
  let up = Int64.to_int (Int64.min next (Int64.of_int max_int)) in
  let down = Int64.to_int (Int64.max previous (Int64.of_int min_int)) in
  { i; up; down; wrap = Int64.to_int next }

let () =
  let arrays = Iarray.init lengths (fun n ->
    Iarray.init n (fun j -> (n * 1024) + j)) in
  let cases = Iarray.init 256 expectation in
  let check slot =
    let n = slot mod lengths in
    let j = ((slot / lengths) + (slot * 73)) mod 256 in
    let { i; up; down; wrap } = Iarray.get cases j in
    let neighbor =
      if i >= 0 && i < n - 1 then (n * 1024) + up else -1 in
    Cursor.advance i = up && Cursor.retreat i = down &&
    Cursor.cycle i = wrap && Cursor.reversible i &&
    Cursor.forward i &&
    Cursor.next (Iarray.get arrays n) i (-1) = neighbor in
  let width = int_of_string Sys.argv.(3) in
  if width <> 1 && width <> 256 then invalid_arg "width";
  let group block =
    let stop = (block + 1) * width in
    let rec scan i = i = stop || (check i && scan (i + 1)) in
    scan (block * width) in
  Runner.run ~size:(size / width) ~depth:lengths ~grain:(1024 / width)
    ~failure:"cursor mismatch" (if width = 1 then check else group)
