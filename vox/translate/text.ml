(* The spelling of generated AnTT. *)
let app head args = if args = [] then head else "(" ^ String.concat " " (head :: args) ^ ")"

(* A large term is built as a tree and written once. Joining texts at every level would copy
   the innermost ones over and over. *)
type tree = Word of string | App of string * tree list | Line of tree

let write tree =
  let buffer = Buffer.create 1024 in
  let rec go = function
    | Word word -> Buffer.add_string buffer word
    | App (head, args) ->
      Buffer.add_char buffer '(';
      Buffer.add_string buffer head;
      List.iter (fun arg -> Buffer.add_char buffer ' '; go arg) args;
      Buffer.add_char buffer ')'
    | Line tree -> Buffer.add_string buffer "\n      "; go tree in
  go tree;
  Buffer.contents buffer

(* Source programs cannot use subscript digits, so these names never collide with theirs. *)
let indexed letter i =
  let digit c = Printf.sprintf "\xe2\x82%c" (Char.chr (0x80 + Char.code c - Char.code '0')) in
  letter ^ String.concat "" (List.map digit (List.of_seq (String.to_seq (string_of_int i))))

let parens separator items = "(" ^ String.concat separator items ^ ")"
let product = parens ", "

(* The text between a prefix and a suffix. *)
let inside prefix suffix text =
  let start = String.length prefix and length = String.length text - String.length prefix - String.length suffix in
  if length >= 0 && String.starts_with ~prefix text && String.ends_with ~suffix text then Some (String.sub text start length)
  else None

let contains part whole =
  let n = String.length part and last = String.length whole - String.length part in
  let rec same i k = k = n || (whole.[i + k] = part.[k] && same i (k + 1)) in
  let rec from i = i <= last && (same i 0 || from (i + 1)) in
  from 0

(* Rename names in generated code. *)
let map_tokens rename body =
  let result = Buffer.create (String.length body) in
  let separator = function '(' | ')' | ',' | ' ' | '\n' | '\t' -> true | _ -> false in
  let start = ref 0 in
  let word stop = Buffer.add_string result (rename (String.sub body !start (stop - !start))) in
  String.iteri (fun i c -> if separator c then (word i; Buffer.add_char result c; start := i + 1)) body;
  word (String.length body);
  Buffer.contents result

(* The names in generated code. Only spaces, parentheses and commas separate them. *)
let tokens body =
  let words = Hashtbl.create 64 in
  let separator = function '(' | ')' | ',' | ' ' | '\n' | '\t' -> true | _ -> false in
  let start = ref 0 in
  let word stop = if stop > !start then Hashtbl.replace words (String.sub body !start (stop - !start)) () in
  String.iteri (fun i c -> if separator c then (word i; start := i + 1)) body;
  word (String.length body);
  words

(* The argument of a constructor, as in [Some 3], [Some (-3)] and [Some (Off 3)]. *)
let argument text =
  let closed = String.contains "({[\"'" text.[0] in
  if text.[0] = '-' || (String.contains text ' ' && not closed) then "(" ^ text ^ ")" else text

(* [Color.next] is called [Color·next] here if Color is a submodule. No OCaml name has this dot. *)
let inner_dot = "·"
let path name = Str.split_delim (Str.regexp_string inner_dot) name
let dotted text = String.concat "." (path text)
let undotted name = String.concat inner_dot (String.split_on_char '.' name)

(* A name in the same module as [other]. *)
let beside other name =
  match List.rev (path other) with
  | _ :: (_ :: _ as outer) -> String.concat inner_dot (List.rev (name :: outer))
  | _ -> name
