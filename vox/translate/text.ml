(* The spelling of generated AnTT. *)
let app head args = if args = [] then head else "(" ^ String.concat " " (head :: args) ^ ")"

(* Source programs cannot use subscript digits, so these names never collide with theirs. *)
let indexed letter i =
  let digit c = Printf.sprintf "\xe2\x82%c" (Char.chr (0x80 + Char.code c - Char.code '0')) in
  letter ^ String.concat "" (List.map digit (List.of_seq (String.to_seq (string_of_int i))))
