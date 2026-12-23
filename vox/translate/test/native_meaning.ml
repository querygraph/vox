(* Compare the meaning of each operation on integers with the instruction that this compiler
   makes for it, at zero, at the limits and around the squares and halves of the limits. If the
   meaning has an answer, the machine has the same one. If it has none, the machine's answer is
   wrong or an exception. *)
open Vox_translate

let target : Target.t = { minimum = Z.of_int min_int; maximum = Z.of_int max_int; array_limit = Z.of_int 1024 }
let start : Issue.position = { line = 1; column = 0 }
let source ty : Program.expr = { term = Integer Z.zero; ty; span = { first = start; last = start } }
let make ty node : Resolved.expr = { node; source = source ty }
let integer n = make Program.int (Resolved.Integer (Z.of_int n))

let samples =
  let root = 1 lsl ((Sys.int_size - 1) / 2) in
  let near n = [ n - 1; n; n + 1 ] in
  let either n = near n @ near (-n) in
  List.sort_uniq compare (List.concat_map either [ 0; 2; 7; 100; root; max_int / 3; max_int / 2; max_int ])

type answer = Number of Z.t | Truth of bool | None_

let meaning node ty =
  match Meaning.eval target { layouts = []; locals = []; shared = [] } (make ty node) with
  | Integer n -> Number n
  | Boolean b -> Truth b
  | _ -> invalid_arg "expected a scalar"
  | exception Meaning.Unsafe -> None_

let sum op wraps a b = Resolved.Arithmetic { op; wraps; left = integer a; right = integer b }
let step step wraps a = Resolved.Step { step; wraps; operand = integer a }
let divide part a b = Resolved.Divide { part; left = integer a; right = integer b }

(* The exact result says whether the machine's answer is right. *)
let numbers : (string * (int -> int -> Resolved.node) * (int -> int -> int) * (Z.t -> Z.t -> Z.t) option) list = [
  "+", sum Plus false, ( + ), Some Z.add;
  "-", sum Minus false, ( - ), Some Z.sub;
  "*", (fun a b -> Multiply (integer a, integer b)), ( * ), Some Z.mul;
  "* constant", (fun a b -> Scale { factor = Z.of_int b; swapped = false; operand = integer a }), ( * ), Some Z.mul;
  "/", divide Quotient, ( / ), Some Z.div;
  "mod", divide Remainder, ( mod ), Some Z.rem;
  "succ", (fun a _ -> step Up false a), (fun a _ -> succ a), Some (fun a _ -> Z.succ a);
  "pred", (fun a _ -> step Down false a), (fun a _ -> pred a), Some (fun a _ -> Z.pred a);
  "wrapping +", sum Plus true, ( + ), None;
  "wrapping -", sum Minus true, ( - ), None;
  "wrapping succ", (fun a _ -> step Up true a), (fun a _ -> succ a), None;
  "wrapping pred", (fun a _ -> step Down true a), (fun a _ -> pred a), None ]

let tests : (string * Resolved.comparison * (int -> int -> bool)) list =
  [ "<", Less, ( < ); "<=", At_most, ( <= ); "=", Equal, ( = ) ]

let () =
  let count = ref 0 in
  let check name a b same =
    incr count;
    if not same then (Printf.printf "%d %s %d differs\n" a name b; exit 1) in
  let pair a b =
    List.iter (fun (name, node, native, exact) ->
      let native = try Some (Z.of_int ((Sys.opaque_identity native) a b)) with Division_by_zero -> None in
      check name a b
        (match meaning (node a b) Program.int, native with
         | Number n, Some m -> Z.equal n m
         | None_, Some m -> (match exact with Some exact -> not (Z.equal (exact (Z.of_int a) (Z.of_int b)) m) | None -> false)
         | None_, None -> true
         | _ -> false)) numbers;
    List.iter (fun (name, op, native) ->
      check name a b (meaning (Compare (op, integer a, integer b)) Program.bool = Truth ((Sys.opaque_identity native) a b))) tests in
  List.iter (fun a -> List.iter (pair a) samples) samples;
  Printf.printf "%d operations agree with this machine\n" !count
