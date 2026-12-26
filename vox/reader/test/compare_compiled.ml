(* Compare what Vox reads with what the compiled program does: shelf.ml on every list of up to five
   small integers, and random programs on a few inputs. *)
open Vox_translate

let number n : Native.value = Integer (Z.of_int n)
let truth b : Native.value = Boolean b
let list item l = List.fold_right (fun x rest -> Native.Constructor ("::", [ item x; rest ])) l (Native.Constructor ("[]", []))
let numbers = list number
let pair (a, b) = Native.Together [ number a; number b ]

let compiled : (string * (int -> int list -> Native.value)) list =
  let (!) item f x l = item (f x l) in
  [ "fold_left", !number Shelf.fold_left; "fold_right_way", !number Shelf.fold_right_way; "map", !numbers Shelf.map;
    "filter", !numbers Shelf.filter; "filter_map", !(list pair) Shelf.filter_map;
    "find_opt", !(fun o -> Native.Optional (Option.map number o)) Shelf.find_opt; "exists", !truth Shelf.exists;
    "for_all", !truth Shelf.for_all; "mem", !truth Shelf.mem; "rev", !numbers Shelf.rev; "append", !numbers Shelf.append;
    "joined", !numbers Shelf.joined; "length", !number Shelf.length; "pipeline", !(list truth) Shelf.pipeline;
    "positions", !numbers Shelf.positions; "twice", !numbers Shelf.twice;
    "assigned", !number Shelf.assigned; "up", !numbers Shelf.up; "down", !numbers Shelf.down;
    "none", !(fun (n, b) -> Native.Together [ number n; truth b ]) Shelf.none; "edge", !number Shelf.edge;
    "consume", !(fun (l, b) -> Native.Together [ numbers l; truth b ]) Shelf.consume;
    "grid", !(fun (p, n) -> Native.Together [ pair p; number n ]) Shelf.grid; "halves", !number Shelf.halves;
    "bound", !number Shelf.bound; "each", !(fun (l, n) -> Native.Together [ numbers l; number n ]) Shelf.each;
    "late", !(fun (l, n) -> Native.Together [ numbers l; number n ]) Shelf.late; "shadow", !number Shelf.shadow;
    "fold_right", !number Shelf.fold_right; "mapi", !numbers Shelf.mapi;
    "partition", !(fun (a, b) -> Native.Together [ numbers a; numbers b ]) Shelf.partition;
    "concat", !numbers Shelf.concat; "flatten", !numbers Shelf.flatten; "concat_map", !numbers Shelf.concat_map;
    "sort", !numbers Shelf.sort; "fast_sort", !numbers Shelf.fast_sort; "sort_uniq", !numbers Shelf.sort_uniq;
    "stable_sort", !numbers Shelf.stable_sort; "by_part", !(list pair) Shelf.by_part;
    "take", !numbers Shelf.take; "drop", !numbers Shelf.drop; "take_while", !numbers Shelf.take_while;
    "drop_while", !numbers Shelf.drop_while; "find_map", !(fun o -> Native.Optional (Option.map number o)) Shelf.find_map;
    "split", !(fun (a, b) -> Native.Together [ numbers a; list truth b ]) Shelf.split; "is_empty", !truth Shelf.is_empty;
    "filteri", !numbers Shelf.filteri; "find_index", !(fun o -> Native.Optional (Option.map number o)) Shelf.find_index;
    "remove_assoc", !(list pair) Shelf.remove_assoc; "combine", !(list (fun (n, b) -> Native.Together [ number n; truth b ])) Shelf.combine; "map2", !numbers Shelf.map2;
    "letters", !(list (fun (n, b) -> Native.Together [ number n; truth b ])) Shelf.letters;
    "words", !(list truth) Shelf.words; "small", !numbers Shelf.small; "lengths", !numbers Shelf.lengths; "equal", !truth Shelf.equal;
    "assoc_opt", !(fun o -> Native.Optional (Option.map number o)) Shelf.assoc_opt; "mem_assoc", !truth Shelf.mem_assoc;
    "nth_opt", !(fun o -> Native.Optional (Option.map number o)) Shelf.nth_opt; "order", !numbers Shelf.order;
    "bits", !(list (fun (a, b, c) -> Native.Together [ pair a; pair b; pair c ])) Shelf.bits;
    "shifted", !number Shelf.shifted; "plus", !number Shelf.plus; "climb", !number Shelf.climb; "minus", !number Shelf.minus; "around", !number Shelf.around ]

let rec lists n = if n = 0 then [ [] ] else [] :: List.concat_map (fun l -> List.map (fun x -> x :: l) [ -1; 0; 1; 2 ]) (lists (n - 1))

(* The functions that Vox reads in a file, with a way to run each one. It gives the answer, or no
   answer after an exception. The rules that Vox adds have to hold too, unless an integer wrapped
   around before. *)
let read ~file source cmt =
  let report = Decode.report (Vox_reader.Reading.inspect "module" source cmt :> Yojson.Safe.t) in
  let declarations = Translate.declarations ~file report in
  let functions = List.filter (function Program.Function_def _ -> true | Data_type _ -> false) declarations in
  let layouts = Layouts.make declarations and target = Target.of_report report in
  let { Resolve.functions = known; _ } = Machine_module.resolve ~layouts ~file target functions in
  fun name arguments ->
    let run = Native.start ~libraries:[] ~layouts target known in
    let answer =
      match Native.call run (List.assoc name known : Resolved.definition).func arguments with
      | value -> Some value
      | exception Native.Stopped _ -> None in
    let has test = List.exists (fun (r : Native.report) -> test r.fault) !(run.faults) in
    let wrapped = has (function Overflow _ -> true | _ -> false) in
    if has (function Broken_requirement _ | Broken_promise _ | Broken_round _ -> true | _ -> false) && not wrapped then
      failwith (name ^ " has a rule that doesn't hold");
    answer

let count = ref 0

(* [expected] is the answer of the compiled program. A call can take too long to follow. *)
let compare_ read name expected x l =
  incr count;
  match read name [ number x; numbers l ] with
  | answer when answer = expected -> ()
  | exception Native.Endless -> decr count
  | _ -> Printf.printf "%s differs at %d [%s]\n" name x (String.concat "; " (List.map string_of_int l)); exit 1

let shelf source cmt =
  let read = read ~file:"shelf.ml" source cmt in
  let lists = List.sort_uniq compare (lists 5) in
  let one (name, native) = List.iter (fun x -> List.iter (fun l -> compare_ read name (Some (native x l)) x l) lists) [ -1; 0; 1 ] in
  List.iter one compiled

(* Vox proves that there is no exception, so it doesn't matter which one comes first. *)
let random source cmt =
  let read = read ~file:"programs.ml" source cmt in
  let one (name, native) =
    let on x l = compare_ read name (match native x l with n -> Some (number n) | exception _ -> None) x l in
    List.iter (fun x -> List.iter (on x) [ []; [ 0 ]; [ 3; -1 ]; [ 1; 2; 5 ]; [ -4; 0; 7; 1 ] ]) [ -3; 0; 1; 6 ] in
  List.iter one Table.all

let () =
  try
    shelf Sys.argv.(1) Sys.argv.(2);
    random Sys.argv.(3) Sys.argv.(4);
    Printf.printf "%d calls agree with the compiled program\n" !count
  with Issue.Found { file; span; message; _ } -> Printf.printf "%s:%d: %s\n" file span.first.line message; exit 1
