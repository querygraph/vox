(* Compare what Vox reads with what the compiled program does: shelf.ml and basics.ml on every list of up to five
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
    "fold_left_map", !(fun (n, l) -> Native.Together [ number n; numbers l ]) Shelf.fold_left_map;
    "rev_map", !numbers Shelf.rev_map; "find", !number Shelf.find; "assoc", !truth Shelf.assoc; "nth", !number Shelf.nth; "find_all", !numbers Shelf.find_all;
    "same_option", !(fun (b, o) -> Native.Together [ truth b; Native.Optional (Option.map number o) ]) Shelf.same_option;
    "letters", !(list (fun (n, b) -> Native.Together [ number n; truth b ])) Shelf.letters;
    "words", !(list truth) Shelf.words; "small", !numbers Shelf.small; "lengths", !numbers Shelf.lengths; "equal", !truth Shelf.equal;
    "assoc_opt", !(fun o -> Native.Optional (Option.map number o)) Shelf.assoc_opt; "mem_assoc", !truth Shelf.mem_assoc;
    "nth_opt", !(fun o -> Native.Optional (Option.map number o)) Shelf.nth_opt; "order", !numbers Shelf.order;
    "bits", !(list (fun (a, b, c) -> Native.Together [ pair a; pair b; pair c ])) Shelf.bits;
    "shifted", !number Shelf.shifted; "plus", !number Shelf.plus; "climb", !number Shelf.climb; "minus", !number Shelf.minus; "around", !number Shelf.around ]

(* An array has the elements of the list, and a string has a letter for each. *)
let array default items =
  Native.Array { length = Z.of_int (List.length items); default;
                 cells = List.filter (fun (_, item) -> item <> default) (List.mapi (fun i item -> (Z.of_int i, item)) items) }

(* What to run: how to give it a list, and which position of an array to look at if it returns one. *)
type entry = { name : string; given : int list -> Native.value; position : int option; native : int -> int list -> Native.value }
let entry ?position ?(given = numbers) name native = { name; given; position; native }

let basic =
  let on_list name f = [ entry name (fun x l -> numbers (f x l)) ] in
  let elements l = array (number 0) (List.map number l) in
  let on_array name result f = [ entry ~given:elements name (fun x l -> result (f x (Iarray.of_list l))) ] in
  (* No list here is longer than 3, so the first and the last position are outside of the array. *)
  let to_array name f =
    let at position = entry ~position ~given:elements name (fun x l -> number (Iarray.get (f x (Iarray.of_list l)) position)) in
    List.map at [ -1; 0; 1; 2; 3 ] in
  let on_text name result f =
    [ entry name ~given:(fun l -> array (Native.Character '\000') (List.map (fun n -> Native.Character (Basics.letter n)) l))
        (fun x l -> result (f x (String.of_seq (List.to_seq (List.map Basics.letter l))))) ] in
  (* A string that is made can also be looked at only at a position. *)
  let to_text name f =
    let at position = entry ~position name ~given:(fun l -> array (Native.Character '\000') (List.map (fun n -> Native.Character (Basics.letter n)) l))
        (fun x l -> Native.Character (String.get (f x (String.of_seq (List.to_seq (List.map Basics.letter l)))) position)) in
    List.map at [ -1; 0; 1; 2; 3 ] in
  let found o = Native.Optional (Option.map number o) in
  List.concat Basics.[
    on_list "numbers" numbers; on_list "bools" bools; on_list "characters" characters; on_list "cases" cases; on_list "pairs" pairs;
    on_list "adapted" adapted; on_list "options" options; on_list "results" results; on_list "get" get; on_list "head" head; on_list "tail" tail;
    on_array "array_length" number array_length; on_array "array_get" number array_get; on_array "array_fold" number array_fold;
    on_array "array_exists" truth array_exists; on_array "array_for_all" truth array_for_all;
    on_array "array_find_opt" found array_find_opt; on_array "array_find_index" found array_find_index;
    to_array "array_map" array_map; to_array "array_mapi" array_mapi; to_array "array_init" array_init;
    on_array "array_searched" (list number) array_searched; on_array "array_twice" (list number) array_twice;
    on_text "text_length" number text_length; on_text "text_get" number text_get; on_text "text_fold" number text_fold;
    on_text "text_exists" truth text_exists; on_text "text_for_all" truth text_for_all; on_text "text_equal" truth text_equal;
    on_text "text_empty" truth text_empty; on_text "text_joined" (list number) text_joined; on_text "text_past" number text_past;
    on_text "text_sub" number text_sub; on_text "text_rest" number text_rest; on_text "text_sides" (list number) text_sides;
    to_text "text_map" text_map; to_text "text_mapi" text_mapi; to_text "text_init" text_init;
    on_text "text_twice" (list number) text_twice; on_text "text_made" (list number) text_made; on_text "text_letter" (list number) text_letter;
    on_text "text_searched" (list number) text_searched; on_text "text_nested" (list number) text_nested;
    List.map (fun position -> entry ~position ~given:elements "text_letters" (fun x l -> Native.Character (String.get (text_letters x (Iarray.of_list l)) position))) [ -1; 0; 1; 2 ];
    on_text "text_concat" (list number) text_concat ]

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
  fun ?position name arguments ->
    let run = Native.start ~libraries:[] ~layouts ?position:(Option.map Z.of_int position) target known in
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

(* A call can take too long to follow. Vox proves that there is no exception, so it doesn't matter which
   one comes first. *)
let compare_ read { name; given; position; native } x l =
  incr count;
  let expected = match native x l with value -> Some value | exception _ -> None in
  match read ?position name [ number x; given l ] with
  | answer when answer = expected -> ()
  | exception Native.Endless -> decr count
  | _ -> Printf.printf "%s differs at %d [%s]\n" name x (String.concat "; " (List.map string_of_int l)); exit 1

let run ~file entries ~numbers ~lists source cmt =
  let read = read ~file source cmt in
  List.iter (fun entry -> List.iter (fun x -> List.iter (compare_ read entry x) lists) numbers) entries

let () =
  try
    let lists size = List.sort_uniq compare (lists size) in
    let few = [ -1; 0; 1 ] in
    run ~file:"shelf.ml" (List.map (fun (name, f) -> entry name f) compiled) ~numbers:few ~lists:(lists 5) Sys.argv.(1) Sys.argv.(2);
    run ~file:"basics.ml" basic ~numbers:few ~lists:(lists 3) Sys.argv.(3) Sys.argv.(4);
    run ~file:"programs.ml" (List.map (fun (name, f) -> entry name (fun x l -> number (f x l))) Table.all)
      ~numbers:[ -3; 0; 1; 6 ] ~lists:[ []; [ 0 ]; [ 3; -1 ]; [ 1; 2; 5 ]; [ -4; 0; 7; 1 ] ] Sys.argv.(5) Sys.argv.(6);
    Printf.printf "%d calls agree with the compiled program\n" !count
  with Issue.Found { file; span; message; _ } -> Printf.printf "%s:%d: %s\n" file span.first.line message; exit 1
