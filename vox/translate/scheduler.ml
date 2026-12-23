(* The proof about the scheduler that parallel calls share. The reader took the arithmetic and the
   protocol of the compiled scheduler apart, and the proof is about exactly those. *)
module J = Yojson.Safe.Util

type use = Fresh | Pooled | Ranges

let get = J.member
let text name j = J.to_string (get name j)
let replace a b whole = String.concat b (Str.split_delim (Str.regexp_string a) whole)
let occurrences part whole = List.length (Str.split_delim (Str.regexp_string part) whole) - 1

(* A term of the scheduler, as the proof writes it. Types are checked on every branch. *)
let rec term ~depth expected node =
  let op = text "op" node and args = J.to_list (get "args" node) in
  let fail () = failwith (Printf.sprintf "unsupported %s at %s" op expected) in
  if text "type" node <> expected then fail ();
  let sub ?(depth = depth) expected node = term ~depth expected node in
  let binary name result =
    match args with
    | [ a; b ] when result = expected -> let a = sub "int" a in Text.app name [ a; sub "int" b ]
    | _ -> fail () in
  let numeral = Digits.spell ~zero:"zero" ~suc:"suc" ~twice:"twiceNat" in
  match op, expected, args with
  | "Stdlib.+", _, _ -> binary "add" "int"
  | "Stdlib.-", _, _ -> binary "sub" "int"
  | "Stdlib.*", _, _ -> binary "mul" "int"
  | "Stdlib./", _, _ -> binary "div" "int"
  | "Stdlib.min", _, _ -> binary "minimum" "int"
  | "Stdlib.<", _, _ -> binary "lt" "bool"
  | "Stdlib.>", _, _ -> binary "gt" "bool"
  | "Stdlib.=", _, _ -> binary "eq" "bool"
  | "literal", "int", [ (`Int _ | `Intlit _ as n) ] when Z.sign (Decode.whole n) >= 0 ->
    Text.app "lit" [ numeral (Decode.whole n) ]
  | "var", "int", [ `Int i ] when i >= 0 && i < depth -> Text.app "arg" [ numeral (Z.of_int i) ]
  | "Stdlib.Sys.max_array_length", "int", [] -> "(limit)"
  | "Stdlib.||", "bool", [ a; b ] -> let a = sub "bool" a in Text.app "either" [ a; sub "bool" b ]
  | "if", "int", [ test; a; b ] ->
    let test = sub "bool" test in
    let a = sub "int" a in
    Text.app "branch" [ test; a; sub "int" b ]
  | "seq", "int", [ guard; rest ] ->
    (* The only effect is a guard that raises [Invalid_argument]. *)
    let raises failure =
      text "op" failure = "Stdlib.invalid_arg" && text "type" failure = "unit"
      && match J.to_list (get "args" failure) with
         | [ message ] -> text "op" message = "string" && text "type" message = "string"
         | _ -> false in
    (match text "op" guard, text "type" guard, J.to_list (get "args" guard) with
     | "if", "unit", [ test; failure ] when raises failure ->
       let test = sub "bool" test in
       Text.app "guard" [ test; sub "int" rest ]
     | _ -> fail ())
  | "let", "int#int", [ value; body ] ->
    let value = sub "int" value in
    Text.app "bind" [ value; sub ~depth:(depth + 1) expected body ]
  | "pair", "int#int", [ a; b ] -> let a = sub "int" a in Text.app "pair" [ a; sub "int" b ]
  | _ -> fail ()

(* The steps of a protocol. Only constructors that the reviewed proof declares may appear. *)
let protocol fragment datatype part =
  let proof = Library.file fragment in
  let declared =
    match Str.bounded_split_delim (Str.regexp_string ("data " ^ datatype ^ " : Type 0 where\n")) proof 2 with
    | [ _; rest ] -> List.hd (Str.split_delim (Str.regexp_string "\n\n") rest)
    | _ -> failwith ("missing protocol type " ^ datatype) in
  let allowed =
    List.filter_map (fun line ->
      match String.split_on_char ' ' line with
      | [ ""; ""; name; ":"; ty ] when ty = datatype -> Some name
      | _ -> None) (String.split_on_char '\n' declared) in
  let step event =
    let op = text "op" event in
    if not (List.mem op allowed) then begin
      let { first; last } : Issue.span = Decode.span (get "span" event) in
      failwith
        (Printf.sprintf "unknown %s at [[%d, %d], [%d, %d]]" datatype first.line first.column last.line last.column)
    end;
    op in
  match List.map step (J.to_list (get "events" part)) with
  | [] -> failwith (Printf.sprintf "no %s sites" datatype)
  | steps -> String.concat " ∷ " (steps @ [ "[]" ])

let rec fragments = function
  | Fresh -> [ "Claims"; "Schedule"; "Slots"; "Init" ]
  | Pooled -> fragments Fresh @ [ "Mailbox"; "Pool" ]
  | Ranges -> fragments Pooled @ [ "Ranges"; "Partition"; "Adapters" ]

(* What the kernels are asked about the scheduler, in addition to the claims of the program. *)
let rec claims = function
  | Fresh ->
    [ "count_ok"; "range_ok"; "slots_ok"; "duplicate"; "missing"; "leaked"; "indexed"; "disjoint"; "cursor_safe"; "fresh";
      "joined"; "init_ok" ]
  | Pooled ->
    claims Fresh
    @ [ "counted"; "can_report"; "drained"; "main_first"; "worker_error"; "propagated"; "pool_code"; "all_returned"; "reusable";
        "quiescent"; "restart"; "pooled_init" ]
  | Ranges ->
    claims Pooled @ [ "partition"; "scheduler_code"; "ranges_safe"; "inline_ranges"; "fresh_ranges"; "pooled_ranges" ]

(* [sites] are the calls, with whether each one divides its input into ranges. *)
let use sites =
  if List.exists fst sites then Ranges
  else if List.exists (fun (_, (s : Program.schedule)) -> s.pool <> None) sites then Pooled
  else Fresh

(* Both parts of the report have to mean the same compiled interface. *)
let same_import base user context =
  let name = text "unit" base in
  let field f = get name (get f base) <> `Null && get name (get f base) = get name (get f user) in
  if not (field "imports" && field "interfaces") then
    failwith (Printf.sprintf "inconsistent %s import for %s" context name)

(* How the scheduler was compiled. The proof is about code from this compilation only. *)
let environment = `Assoc [ "LEANOX_VOX", `String "1"; "OCAMLPARAM", `String "_,bin-annot=1,g=0" ]

(* Every file that a program links or reads for a parallel call, and no other. *)
let objects ~adapter =
  let files unit_ ~interface =
    List.map (( ^ ) unit_) ([ ".cmi"; ".cmx"; ".o"; ".cmt" ] @ if interface then [ ".cmti" ] else []) in
  files "aurox" ~interface:false @ files "aurox__Parallel" ~interface:true
  @ if adapter then files "aurox__Scheduler" ~interface:true else []

let same_target a b = get "intBits" a = get "intBits" b && get "arrayLimit" a = get "arrayLimit" b
let expect condition message = if not condition then failwith message

let source ~file ~report sites =
  let runtime = get "parallel" report in
  if runtime = `Null then failwith "a parallel call needs the checked Aurox implementation";
  let code = get "code" runtime and api = get "interface" runtime in
  let ranges = List.exists fst sites in
  let adapter = get "scheduler" runtime in
  let outside = get "selection" report <> `Null && J.member "outside" (get "selection" report) <> `Null in
  if adapter <> `Null then expect (ranges || outside) "unused range scheduler"
  else expect (not ranges) "missing range scheduler";
  same_import code report "parallel";
  let object_ name = get name (get "objects" runtime) in
  let found = List.sort compare (J.keys (get "objects" runtime)) in
  expect
    (Yojson.Safe.sort (get "environment" runtime) = environment
     && found = List.sort compare (objects ~adapter:(adapter <> `Null))
     && text "unit" code = "Aurox__Parallel" && get "uid" api <> `Null
     && get "digest" api = get "Aurox__Parallel" (get "imports" code) && same_target code report)
    "different parallel interface, implementation or target";
  let same_wrapper unit_ user =
    List.for_all (fun f -> get "Aurox" (get f unit_) = get "Aurox" (get f user)) [ "imports"; "interfaces" ] in
  expect (get "Aurox" (get "imports" code) <> `Null && same_wrapper code report) "different Aurox wrapper at the call";
  let imported name unit_ = object_ (name ^ ".cmi") = get unit_ (get "interfaces" report) in
  expect (imported "aurox" "Aurox" && imported "aurox__Parallel" "Aurox__Parallel") "changed imported Aurox interface";
  let maximum = Z.pred (Z.shift_left Z.one (J.to_int (get "intBits" report) - 1)) in
  let limit = Decode.whole (get "arrayLimit" report) in
  expect (Z.leq (Z.shift_left limit 1) maximum) "insufficient room for the final scheduler cursor";
  let check uid name (_, (s : Program.schedule)) =
    if `String s.scheduler <> uid then Issue.contract ~file s.place "expected the checked %s declaration" name in
  let settings (_, (s : Program.schedule)) =
    let fits = function Program.Fixed n -> Z.leq n maximum | Given _ -> true in
    expect (fits s.jobs && fits s.grain) "parallel settings exceed the native integer range" in
  let divided = List.filter fst sites in
  List.iter (fun site -> settings site; if not (fst site) then check (get "uid" api) "Aurox.Parallel.init" site) sites;
  let use = use sites in
  if use = Pooled then expect (get "pool" code <> `Null) "missing implementation of the selected pool";
  let chunks, interval =
    match J.to_list (get "definitions" code) with
    | [ a; b ] when text "name" a = "chunks" && text "name" b = "range" ->
      let arity part = List.length (J.to_list (get "params" part)) in
      expect (arity a = 2 && arity b = 3) "unexpected arities";
      term ~depth:2 "int" (get "body" a), term ~depth:3 "int#int" (get "body" b)
    | _ -> failwith "unexpected bindings" in
  if List.exists (fun (_, s) -> Program.supplied s <> []) sites then
    (* The scheduler checks a job count itself, before it asks for chunks. *)
    expect
      (String.starts_with chunks
         ~prefix:"(guard (either (lt (arg zero) (lit (suc zero))) (either (lt (arg (suc zero)) (lit zero)) \
                  (gt (arg (suc zero)) (limit)))) ")
      "unexpected guard on the scheduler grain";
  if adapter <> `Null then begin
    same_import code adapter "range partition";
    same_import adapter report "range call";
    let map = get "map" runtime in
    expect
      (text "unit" adapter = "Aurox__Scheduler" && get "uid" map <> `Null
       && get "digest" map = get "Aurox__Scheduler" (get "imports" adapter)
       && imported "aurox__Scheduler" "Aurox__Scheduler" && same_target adapter report && same_wrapper adapter report)
      "different scheduler interface, implementation or target";
    List.iter (check (get "uid" map) "Aurox.Scheduler.map") divided
  end;
  let sections part names fragment datatype =
    List.map (fun name -> "@" ^ String.uppercase_ascii name ^ "@", protocol fragment datatype (get name part)) names in
  let protocols =
    (if get "pool" code = `Null then [] else sections (get "pool" code) [ "dispatcher"; "adapter" ] "Pool" "PoolOp")
    @ (if adapter = `Null then []
       else sections (get "scheduler" adapter) [ "ranges"; "fresh"; "pooled" ] "Adapters" "ScheduleOp") in
  let once slot value whole =
    expect (occurrences slot whole = 1) ("missing or ambiguous slot " ^ slot);
    replace slot value whole in
  let arithmetic = once "@COUNT@" chunks (Library.file "check.antt") |> once "@RANGE@" interval in
  let parts name =
    match Str.bounded_split_delim (Str.regexp_string "\n\n") (Library.file name) 2 with
    | [ imports; body ] -> imports, body
    | _ -> failwith ("unexpected proof fragment " ^ name) in
  let imports, bodies = List.split (List.map parts (fragments use)) in
  let whole = String.concat "\n" (imports @ [ arithmetic ] @ bodies) in
  let whole = List.fold_left (fun whole (slot, steps) -> replace slot steps whole) whole protocols in
  expect (not (String.contains whole '@')) "incomplete captured protocol";
  whole
