(* The spelling of generated AnTT. *)
let app head args = if args = [] then head else "(" ^ String.concat " " (head :: args) ^ ")"

(* Source programs cannot use subscript digits, so these names never collide with theirs. *)
let indexed letter i =
  let digit c = Printf.sprintf "\xe2\x82%c" (Char.chr (0x80 + Char.code c - Char.code '0')) in
  letter ^ String.concat "" (List.map digit (List.of_seq (String.to_seq (string_of_int i))))

let parens separator items = "(" ^ String.concat separator items ^ ")"
let product = parens ", "

let contains part whole =
  let n = String.length part in
  let rec at i = i + n <= String.length whole && (String.sub whole i n = part || at (i + 1)) in
  at 0

(* The names in generated code. Only spaces, parentheses and commas separate them. *)
let tokens body =
  let words = Hashtbl.create 64 in
  let separator = function '(' | ')' | ',' | ' ' | '\n' | '\t' -> true | _ -> false in
  let start = ref 0 in
  let word stop = if stop > !start then Hashtbl.replace words (String.sub body !start (stop - !start)) () in
  String.iteri (fun i c -> if separator c then (word i; start := i + 1)) body;
  word (String.length body);
  words
