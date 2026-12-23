type t = { binaries : string list; statements : (string * string) list; dependencies : (string * int) list }

let replay = "----- Vox kernel replay -----\n"
let no_native = "items that took an answer from native code: 0"
let no_statements_alone = "not checked: 0 files with statements alone, 0 second files"
let fail = failwith
let failf format = Printf.ksprintf failwith format
let starts prefix text = String.starts_with ~prefix text
let after prefix text = Str.string_after text (String.length prefix)
let count part text = List.length (Str.full_split (Str.regexp_string part) text |> List.filter (function Str.Delim _ -> true | _ -> false))

(* The name and the statement on the line [ "vox.Name" : statement ]. *)
let shown line =
  let prefix = "\"vox." and separator = "\" : " in
  if not (starts prefix line) then None
  else
    let line = after prefix line in
    match Str.search_forward (Str.regexp_string separator) line 0 with
    | exception Not_found -> None
    | stop ->
      let name = String.sub line 0 stop and statement = Str.string_after line (stop + String.length separator) in
      if statement <> "" then Some (name, statement) else None

(* How many other items it rests on, if no axiom is among them. *)
let trust line =
  let pattern = Str.regexp ("^-- it rests on \\([0-9]+\\) other items?; " ^ Str.quote no_native ^ "; axioms: none$") in
  if Str.string_match pattern line 0 then Some (int_of_string (Str.matched_group 1 line)) else None

(* Each claim is printed on one line, and the next line says what it rests on. *)
let rec claims_in = function
  | line :: next :: rest ->
    (match shown line, trust next with
     | Some (name, statement), Some items -> (name, (statement, items)) :: claims_in rest
     | _ -> claims_in (next :: rest))
  | _ -> []

let read ?(wrong = []) ?(core = []) ~claims output =
  let before, checked =
    match Str.bounded_split_delim (Str.regexp_string replay) output 2 with
    | [ before; checked ] -> before, checked
    | _ -> fail "missing AnTT replay" in
  let all = String.split_on_char '\n' output and lines = String.split_on_char '\n' checked in
  let warned line = if count "warning:" line > 0 then fail ("AnTT warning during replay. " ^ line) in
  List.iter warned all;
  (* These show that the same programs, in the same run, do refuse what isn't proved. *)
  let refused control =
    if List.length (List.filter (( = ) ("rejected " ^ control)) all) <> 1 then
      failf "missing AnTT rejection for %s" control in
  List.iter refused ([ "hole"; "axiom" ] @ wrong);
  let by_kernels = List.concat_map (fun claim -> [ "refused new " ^ claim; "refused proved " ^ claim ]) core in
  if List.filter (fun line -> starts "refused " line && line <> "refused ") all <> by_kernels then
    fail "missing or unexpected independent kernel rejection";
  if List.filter (starts "kernel: ") lines <> [ "kernel: new"; "kernel: proved" ] then fail "missing AnTT kernel";
  if count ("native extensions enabled: none; " ^ no_native) checked <> 1
     || not (String.ends_with ~suffix:"\npassed\n" checked)
     || count "-- it rests on " checked <> List.length claims
     || count no_statements_alone checked <> 2 then
    fail "unexpected AnTT trust report";
  let found = claims_in lines in
  let distinct names = List.sort_uniq compare names in
  let once seen (name, _) = if List.mem name seen then failf "duplicate AnTT statement %s" name else name :: seen in
  ignore (List.fold_left once [] found);
  if distinct (List.map fst found) <> distinct claims then fail "incomplete kernel statement report";
  { binaries = List.filteri (fun i _ -> i < 2) (String.split_on_char '\n' before);
    statements = List.map (fun (name, (statement, _)) -> name, statement) found;
    dependencies = List.map (fun (name, (_, items)) -> name, items) found }
