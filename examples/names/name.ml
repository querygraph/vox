let letter = function 'a'..'z' | '_' -> true | _ -> false
let digit = function '0'..'9' -> true | _ -> false

let keyword = function "let" | "in" | "if" -> true | _ -> false

let allowed s i =
  0 <= i && i < String.length s && (letter s.[i] || digit s.[i])

let clean s = String.for_all (fun c -> letter c || digit c) s
[@@vox.test allowed]

(* A name starts with a letter. *)
let starts s = String.length s > 0 && letter s.[0]
let initial s = s.[0] [@@vox.requires starts]

let valid s = starts s && not (keyword s)

let in_range _digit value = 0 <= value && value <= 9
let value = function
  | '0'..'9' as c -> Char.code c - Char.code '0'
  | _ -> 0
[@@vox.ensures in_range]

let so_far s seen total = 0 <= total && total <= seen && seen <= String.length s
let fits s total = 0 <= total && total <= String.length s
let digits s =
  String.fold_left (fun total c -> if digit c then total + 1 else total) 0 s
[@@vox.invariant so_far] [@@vox.ensures fits]
