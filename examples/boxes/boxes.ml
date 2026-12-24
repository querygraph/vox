type box = Large | Medium | Small

(* Can [a] be under [b]? *)
let carries a b =
  match a, b with
  | Large, _ | Medium, (Medium | Small) | Small, Small -> true
  | Medium, Large | Small, (Large | Medium) -> false

let rec insert box = function
  | [] -> [ box ]
  | next :: rest -> if carries box next then box :: next :: rest else next :: insert box rest

let rec stack = function
  | [] -> []
  | box :: rest -> insert box (stack rest)

(* Each box carries all that are above it. *)
let bottom box above = List.for_all (fun other -> carries box other) above

let rec safe = function
  | [] -> true
  | box :: above -> bottom box above && safe above

(* What one more box changes. *)
let lower a b boxes = if carries a b && bottom b boxes then bottom a boxes else true
[@@vox.check]

let one_more a box boxes = bottom a (insert box boxes) = (carries a box && bottom a boxes)
[@@vox.check]

let stays_safe box boxes = if safe boxes then safe (insert box boxes) else true
[@@vox.check]

(* So the whole stack is safe, and no box is lost. *)
let always_safe boxes = safe (stack boxes)
[@@vox.check]

let finds a box boxes = List.mem a (insert box boxes) = (a = box || List.mem a boxes)
[@@vox.check]

let same_boxes a boxes = List.mem a (stack boxes) = List.mem a boxes
[@@vox.check]
