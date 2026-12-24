type film = { id : int; year : int; stars : int }

(* [before a b] says whether [a] can come before [b]. *)
let rec insert before x = function
  | [] -> [ x ]
  | y :: rest -> if before x y then x :: y :: rest else y :: insert before x rest

let rec sort before = function
  | [] -> []
  | x :: rest -> insert before x (sort before rest)

let rec sorted before = function
  | x :: (y :: _ as rest) -> before x y && sorted before rest
  | _ -> true

let older a b = a.year <= b.year
let better a b = a.stars > b.stars || (a.stars = b.stars && older a b)

let by_year films = sort older films
let by_stars films = sort better films

(* For every order: no film gets lost. *)
let one_more before film films = List.length (insert before film films) = 1 + List.length films
[@@vox.check]

let same_length before films = List.length (sort before films) = List.length films
[@@vox.check]

(* For these two: the films end up in this order. *)
let stays_older film films = if sorted older films then sorted older (insert older film films) else true
[@@vox.check]

let oldest_first films = sorted older (by_year films)
[@@vox.check]

let stays_better film films = if sorted better films then sorted better (insert better film films) else true
[@@vox.check]

let best_first films = sorted better (by_stars films)
[@@vox.check]
