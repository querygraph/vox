(* One string after another, as in [a ^ b].

   The result needs memory for all of its characters, so its length comes nowhere near [max_int].
   If the memory runs out first, the program stops, as it does for a list that gets too long. The
   proof covers a string of any length, so there the sum of the two lengths stops at [max_int]. The
   same goes for [String.length a + String.length b], see [Counts]. *)
open Program

(* [^] gets the new length as its first argument, and names both strings first. The compiled
   program computes the right one first. *)
let join slot (e : expr) a b =
  let variable slot = { e with term = Var slot } in
  let named slot name value body =
    { e with term = Let ({ shape = Bind { slot; name }; pattern_type = string; pattern_span = e.span }, value, body) } in
  let first = variable slot and second = variable (slot + 1) in
  let length s = { s with term = Primitive { name = "Iarray.length"; family = None; args = [ s ]; wraps = false }; ty = int } in
  let size = Counts.total ~slot:(slot + 2) { e with term = Pair []; ty = int } (length first) (length second) in
  named (slot + 1) "second" b (named slot "first" a
    { e with term = Primitive { name = "^"; family = None; args = [ size; first; second ]; wraps = false } })

let rec read next (e : expr) =
  let e = map_children (read next) e in
  match e.term with
  | Primitive { name = "^"; args = [ a; b ]; _ } ->
    let slot = !next in
    next := slot + 4;
    join slot e a b
  | _ -> e

let declaration = function
  | Function_def f ->
    let next = ref (unused_slot f) in
    Function_def { f with body = map_body (read next) f.body }
  | d -> d
