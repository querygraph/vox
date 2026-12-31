(* One string after another, as in [a ^ b], and a part of a string, as in [String.sub s from size].

   The result of [a ^ b] needs memory for all of its characters, so its length comes nowhere near
   [max_int]. If the memory runs out first, the program stops, as it does for a list that gets too
   long. The proof covers a string of any length, so there the sum of the two lengths stops at
   [max_int]. The same goes for [String.length a + String.length b], see [Counts]. All of this needs integers
   of 63 bits. With fewer, [Translate] refuses a program that joins strings.

   The arguments get names here. The compiled program computes the last one first. *)
open Program

let with_ (e : expr) ty term = { e with term; ty }
(* A longer constant is compared as a whole. *)
let longest = 64

let primitive ?family e ty name args = with_ e ty (Primitive { name; family; args; wraps = false })
let named (e : expr) slot name (value : expr) body =
  let p = { shape = Bind { slot; name }; pattern_type = value.ty; pattern_span = e.span } in
  with_ e body.ty (Let (p, value, body))
let length s = primitive s int "Iarray.length" [ s ]

(* [^] gets the new length as its first argument. *)
let join slot (e : expr) a b =
  let first = with_ e string (Var slot) and second = with_ e string (Var (slot + 1)) in
  let size = Counts.total ~slot:(slot + 2) (with_ e int (Pair [])) (length first) (length second) in
  named e (slot + 1) "second" b (named e slot "first" a (primitive e string "^" [ size; first; second ]))

(* The part has to be inside of the string. *)
let part slot (e : expr) s from size =
  let whole = with_ e string (Var slot) and start = with_ e int (Var (slot + 1)) and count = with_ e int (Var (slot + 2)) in
  let at_most a b = primitive ~family:"int" e bool "<=" [ a; b ] in
  let zero = with_ e int (Integer Z.zero) in
  let both a b = primitive e bool "&&" [ a; b ] in
  let fits = both (at_most zero start) (both (at_most zero count) (at_most start (primitive e int "-" [ length whole; count ]))) in
  let missing = with_ e string (Raise { name = "Invalid_argument"; message = None }) in
  named e (slot + 2) "size" size (named e (slot + 1) "start" from (named e slot "whole" s
    (with_ e string (If (fits, primitive e string "String.sub" [ whole; start; count ], missing)))))

type side = Start | End

(* Does [s] have [affix] at this side? If [affix] is a short constant, look at each character. *)
let has side slot (e : expr) affix s =
  let number n = with_ e int (Integer (Z.of_int n)) in
  let minus a b = primitive e int "-" [ a; b ] in
  let compare_ op a b = primitive ~family:"int" e bool op [ a; b ] in
  let whole = with_ e string (Var slot) in
  match affix.term with
  | Text text when String.length text <= longest ->
    let size = String.length text in
    let place i = match side with Start -> number i | End -> minus (length whole) (number (size - i)) in
    let same i = compare_ "=" (primitive e char "Iarray.get" [ whole; place i ]) (with_ e char (Integer (Z.of_int (Char.code text.[i])))) in
    let both a b = primitive e bool "&&" [ a; b ] in
    named e slot "whole" s (List.fold_left both (compare_ "<=" (number size) (length whole)) (List.init size same))
  | _ ->
    let wanted = with_ e string (Var (slot + 1)) in
    let from = match side with Start -> number 0 | End -> minus (length whole) (length wanted) in
    let there = primitive e string "String.sub" [ whole; from; length wanted ] in
    let no = with_ e bool (Make ({ family = "bool"; tag = "false" }, [])) in
    named e slot "whole" s (named e (slot + 1) "affix" affix
      (with_ e bool (If (compare_ "<=" (length wanted) (length whole), primitive e bool "=" [ there; wanted ], no))))

let slots = 4

let rec read next (e : expr) =
  let e = map_children (read next) e in
  let fresh () = let slot = !next in next := slot + slots; slot in
  match e.term with
  | Primitive { name = "^"; args = [ a; b ]; _ } -> join (fresh ()) e a b
  | Primitive { name = "String.sub"; args = [ s; from; size ]; _ } -> part (fresh ()) e s from size
  | Primitive { name = "String.starts_with"; args = [ prefix; s ]; _ } -> has Start (fresh ()) e prefix s
  | Primitive { name = "String.ends_with"; args = [ suffix; s ]; _ } -> has End (fresh ()) e suffix s
  | _ -> e

(* Does this function join strings or cut them? *)
let used f =
  List.exists (fun (e : expr) -> match e.term with Primitive { name = "^" | "String.sub"; _ } -> true | _ -> false) (expressions f)

let declaration = function
  | Function_def f ->
    let next = ref (unused_slot f) in
    Function_def { f with body = map_body (read next) f.body }
  | d -> d
