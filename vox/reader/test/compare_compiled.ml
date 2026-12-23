(* Compare what Vox reads in shelf.ml with what the compiled program does, on every list of
   up to five small integers. *)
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
    "assoc_opt", !(fun o -> Native.Optional (Option.map number o)) Shelf.assoc_opt; "mem_assoc", !truth Shelf.mem_assoc;
    "nth_opt", !(fun o -> Native.Optional (Option.map number o)) Shelf.nth_opt; "order", !numbers Shelf.order;
    "bits", !(list (fun (a, b, c) -> Native.Together [ pair a; pair b; pair c ])) Shelf.bits;
    "shifted", !number Shelf.shifted ]

let rec lists n = if n = 0 then [ [] ] else [] :: List.concat_map (fun l -> List.map (fun x -> x :: l) [ -1; 0; 1; 2 ]) (lists (n - 1))

let compare_all () =
  let file = "shelf.ml" in
  let report = Vox_reader.Reading.inspect "module" Sys.argv.(1) Sys.argv.(2) in
  let report = Decode.report (report :> Yojson.Safe.t) in
  let declarations = Translate.declarations ~file report in
  let functions = List.filter (function Program.Function_def _ -> true | Data_type _ -> false) declarations in
  let layouts = Layouts.make declarations and target = Target.of_report report in
  let { Resolve.functions = known; _ } = Machine_module.resolve ~layouts ~file target functions in
  let count = ref 0 in
  let lists = List.sort_uniq compare (lists 5) in
  let compare_ (name, native) =
    let func = (List.assoc name known : Resolved.definition).func in
    let one x l =
      incr count;
      match Native.outcome ~libraries:[] ~layouts target known func [ number x; numbers l ] with
      | Ok value when value = native x l -> ()
      | _ -> Printf.printf "%s differs at %d [%s]\n" name x (String.concat "; " (List.map string_of_int l)); exit 1 in
    List.iter (fun x -> List.iter (one x) lists) [ -1; 0; 1 ] in
  List.iter compare_ compiled;
  Printf.printf "%d calls agree with the compiled program\n" !count

let () =
  try compare_all ()
  with Issue.Found { span; message; _ } -> Printf.printf "shelf.ml:%d: %s\n" span.first.line message; exit 1
