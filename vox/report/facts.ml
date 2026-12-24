(* The parts of a program that a claim depends on, for people and for tools to read. *)
open Vox_translate
open Program

(* {1 Loops and parallel calls} *)

type call = {
  func : func;
  work : traversal;
  name : string;  (* The operation as the author calls it. *)
  first : int;  (* How many arguments, such as a pool, come before the data. *)
  failures : (Issue.span * string) list;  (* Where the callback can raise [Invalid_argument]. *)
  mapping : string option;  (* The plain data function that a worker applies. *)
}

let search_name library search =
  library ^ match search with First_index -> ".find_index" | First_item -> ".find_opt" | Any -> ".exists" | All -> ".for_all"

(* The library that the loop belongs to. *)
let library work =
  match work.length.term with
  | Primitive { args = a :: _; _ } when a.ty = string -> "String"
  | _ -> "Iarray"

(* The reader reports which function of the library builds an array. *)
let builder report name =
  let open Yojson.Safe.Util in
  let same d = member "kind" d = `String "function" && member "name" d = `String name in
  match List.find_opt same (to_list (member "declarations" report)) with
  | Some d -> (match member "operation" (member "body" d) with `String name -> name | _ -> "Iarray.init")
  | None -> "Iarray.init"

let calls report (contents : Proof.contents) =
  let call (d : Resolved.definition) =
    let of_work (work : traversal) =
      let name = match work.operation with
        | Tabulate -> builder report d.func.name
        | Fill { ranges = None; _ } -> "Array.set"
        | Fill { ranges = Some _; _ } -> "Aurox.Scheduler.map"
        | Fold { counter = true; _ } -> "for"
        | Fold { counter = false; _ } -> library work ^ ".fold_left"
        | Search s -> search_name (library work) s
        | Parallel _ -> "Aurox.Parallel.init" in
      let schedule = schedule d.func in
      let first = match schedule with
        | None -> 0
        | Some s -> (if s.pool = None then 0 else 1) + List.length (supplied s) in
      let rec failures (e : Resolved.expr) =
        (match e.node with Fail message -> [ e.source.span, message ] | _ -> []) @ List.concat_map failures (Resolved.children e) in
      let mapping = match d.body with Map { mapped; _ } -> Some mapped.func.name | _ -> None in
      { func = d.func; work; name; first; mapping; failures = List.concat_map failures (Resolved.parts d.body) } in
    Option.map of_work (traversal d.func) in
  List.filter_map call contents.machine

type group = Traversals | Folds | Searches | Workers

let group c =
  match c.work.operation with
  | Tabulate | Fill { ranges = None; _ } -> Traversals
  | Fold _ -> Folds
  | Search _ -> Searches
  | Fill { ranges = Some _; _ } | Parallel _ -> Workers

let stable =
  [ "immutable inputs with stable contents, including any shared aliases"; "successful allocation and no asynchronous cancellation" ]

(* What the claims take for granted about the standard library and the machine. *)
let assumptions kind calls =
  let some test = List.exists (fun c -> test c.work.operation) calls in
  let libraries test =
    let uses name = List.exists (fun c -> test c.work.operation && library c.work = name) calls in
    List.filter uses [ "Iarray"; "String" ] in
  let when_ condition lines = if condition then lines else [] in
  match kind with
  | Traversals ->
    let filled = function Fill _ -> true | _ -> false in
    stable
    @ when_ (some filled)
        [ "Array.make allocates private storage and Array.set changes only its named slot";
          "the for loop visits its inclusive range in order and Iarray.of_array copies the final contents" ]
    @ when_ (some (fun o -> not (filled o)))
        [ "Iarray.init, map and mapi return one callback value at each corresponding index" ]
  | Folds ->
    let counted = function Fold { counter; _ } -> counter | _ -> false in
    stable
    @ when_ (some counted) [ "a fresh int ref is private and the for loop visits its inclusive range in order" ]
    @ List.map (fun name -> name ^ ".fold_left returns the seed on empty input and threads each result in increasing index order")
        (libraries (fun o -> not (counted o)))
  | Searches ->
    let rule (s, library) =
      let visits = search_name library s ^ " tests increasing positions up to the first " in
      if Search.decides s then Printf.sprintf "%s%b result or the end of the input" visits (Search.stops_at s)
      else visits ^ Printf.sprintf "hit and returns its %s or None" (if s = First_item then "value" else "index") in
    let used s = List.map (fun name -> s, name) (libraries (function Search t -> s = t | _ -> false)) in
    stable @ List.map rule (List.concat_map used [ First_index; First_item; Any; All ])
  | Workers ->
    let ranges = some (function Fill _ -> true | _ -> false) in
    let pooled = List.exists (fun c -> match schedule c.func with Some { pool = Some _; _ } -> true | _ -> false) calls in
    [ "immutable inputs with stable contents, including any shared aliases";
      "successful allocation and domain creation, with a valid runtime capacity";
      "linearizable cursor increments and visibility at join";
      "Array.make allocates fresh storage and Iarray.of_array preserves values in index order";
      "Mutex.protect publishes one initialized array and serializes worker reports";
      "disjoint writes are visible after completion and exception handlers receive the value raised";
      "terminating workers, no asynchronous cancellation";
      "execution follows the checked protocol and projects to per-position traces";
      "only values or the first exception are observable, excluding timing and backtraces" ]
    @ when_ ranges
        [ "Array.make creates fresh private storage and writes to distinct slots do not interfere";
          "a completed range executes each iteration of its inclusive for loop once";
          "worker stores project to the checked interleaving and Iarray.of_array copies the joined contents" ]
    @ when_ pooled
        [ "a live pool inside with_pool, one active batch on its owning coordinator";
          "mutex release/acquire visibility and atomic condition waits";
          "one worker report per return, projected onto the checked mailbox transitions" ]

(* {2 Settings} *)

(* The argument with a pool or a setting, by its position and the name that the author gave it. *)
type argument = { parameter : int; argument_name : string }

let argument report func_name parameter =
  let open Yojson.Safe.Util in
  let same d = member "kind" d = `String "function" && member "name" d = `String func_name in
  let d = List.find same (to_list (member "declarations" report)) in
  { parameter; argument_name = to_string (member "name" (List.nth (to_list (member "params" d)) parameter)) }

let pool report (f : func) = function { pool = Some _; _ } -> Some (argument report f.name 0) | _ -> None

let setting report (f : func) s name =
  let first = if s.pool = None then 0 else 1 in
  match List.find_index (fun (n, _) -> n = name) (supplied s) with
  | Some i -> `Parameter (argument report f.name (first + i))
  | None -> `Fixed (match List.assoc name [ "jobs", s.jobs; "grain", s.grain ] with Fixed n -> n | Given _ -> assert false)

let argument_json a = `Assoc [ "name", Json.text a.argument_name; "parameter", `Int a.parameter ]
let setting_json = function `Fixed n -> Json.whole n | `Parameter a -> argument_json a

let schedule_json report f s =
  [ "jobs", setting_json (setting report f s "jobs"); "grain", setting_json (setting report f s "grain") ]
  @ Json.optional "pool" argument_json (pool report f s)

let call_json report c : string * Json.t =
  let failure (span, message) = `Assoc [ "span", Json.span span; "message", Json.text message ] in
  let filled = match c.work.operation with Fill _ -> [ "storage", `Bool true ] | _ -> [] in
  let schedule = match schedule c.func with None -> [] | Some s -> schedule_json report c.func s in
  let ranges = match c.work.operation with Fill { ranges = Some _; _ } -> [ "ranges", `Bool true ] | _ -> [] in
  c.func.name,
  `Assoc
    ([ "operation", Json.text c.name; "span", Json.span c.func.span; "requiresTrue", `Bool (c.func.check <> None);
       "failures", `List (List.map failure c.failures) ]
     @ schedule @ filled @ ranges @ Json.optional "mapping" Json.text c.mapping)

(* {1 Contracts} *)

let rule_json r : Json.t =
  `Assoc
    ([ "name", Json.text r.predicate; "span", Json.span r.rule_span ]
     @ Json.optional "file" Json.text r.rule_file
     @ Json.optional "types" (fun l -> `List (List.map Json.ty l)) r.types
     @ if r.universal then [ "universal", `Bool true ] else [])

let contract_json (f : func) : string * Json.t =
  f.name, Json.object_ (fun (kind, r) -> List.assoc kind rule_kinds, rule_json r) (stated f).rules

(* What Vox cannot check itself: that a caller passes a pure function. *)
let callbacks declarations =
  let positions (f : func) =
    let arrow i = function Arrow _ -> Some (i + 1) | _ -> None in
    if f.public then List.filter_map Fun.id (List.mapi arrow f.inputs) else [] in
  List.filter_map (fun f -> match positions f with [] -> None | l -> Some ((f : func).name, l)) (functions declarations)

let pure = [ "pure"; "total"; "deterministic" ]

let conditions declarations =
  let callback (name, positions) : string * Json.t =
    name, `Assoc [ "positions", `List (List.map (fun i -> `Int i) positions); "requires", Json.texts pure ] in
  let site s : Json.t = `Assoc [ "name", Json.text s.callee; "span", Json.span s.site; "requires", Json.text s.needs ] in
  let functions = functions declarations in
  let having (test : func -> bool) = List.filter test functions in
  Json.nonempty "callbacks" (Json.object_ callback) (callbacks declarations)
  @ Json.nonempty "callSites" (Json.object_ (fun (f : func) -> f.name, `List (List.map site f.sites))) (having (fun f -> f.sites <> []))
  @ Json.nonempty "contracts" (Json.object_ contract_json) (having (fun f -> (stated f).rules <> []))

(* {1 Everything} *)

(* The function in the source that has this one, which may be a loop inside it. *)
let written (f : func) = Option.value f.inside ~default:f.name

(* Where the author asserts something, by function. *)
let checks (contents : Proof.contents) =
  let test e = match e.term with Assert { check; callee = None; _ } | Unreachable { check; _ } -> Some check | _ -> None in
  let tests (d : Resolved.definition) = List.map (fun s -> written d.func, s) (List.filter_map test (expressions d.func)) in
  let found = List.concat_map tests contents.machine in
  let add names (name, _) = if List.mem name names then names else names @ [ name ] in
  let spans name = List.sort_uniq compare (List.filter_map (fun (other, s) -> if other = name then Some s else None) found) in
  List.map (fun name -> name, spans name) (List.fold_left add [] found)

(* Where the author lets an operation wrap around. *)
let wraps (contents : Proof.contents) =
  let wrap e = match e.term with Primitive { wraps = true; name; _ } -> Some (name, e.span) | _ -> None in
  List.concat_map (fun (d : Resolved.definition) -> List.filter_map wrap (expressions d.func)) contents.machine

type entry = { validator : string; worker : string; claim : string; schedule : (func * schedule) option }

let entries (contents : Proof.contents) =
  let entry (d : Resolved.definition) =
    match d.body with
    | Entry { validator; worker; _ } ->
      let schedule = Option.map (fun s -> d.func, s) (schedule worker.func) in
      Some (d.func.name, { validator = validator.func.name; worker = worker.func.name; claim = "Code." ^ Model.claim worker.func; schedule })
    | _ -> None in
  List.filter_map entry contents.machine

(* The functions whose claims assume rules that a library proved. *)
let assumes (contents : Proof.contents) =
  let rules (d : Resolved.definition) =
    match d.context with
    | [] -> None
    | l -> Some (d.func.name, List.map (fun (p : Promise.t) -> p.unit_name ^ "." ^ p.promised) l) in
  List.filter_map rules contents.machine

(* The functions of libraries that a module calls. *)
let imports (contents : Proof.contents) =
  let copied name = List.find_opt (fun (f : func) -> f.name = name) (functions contents.imported) in
  let import e =
    match e.term with
    | Import { unit_name; name; _ } -> Some (unit_name, name)
    | Call (name, _) | Function name -> Option.map (fun (f : func) -> Option.get f.owner, original f.owner name) (copied name)
    | _ -> None in
  let found = List.concat_map (fun f -> List.filter_map import (expressions f)) (functions contents.client) in
  let units = List.sort_uniq compare (List.map fst found) in
  List.map (fun u -> u, List.sort_uniq compare (List.filter_map (fun (v, name) -> if u = v then Some name else None) found)) units

(* The parts of a unit that the author left out of the proof. *)
let selections report =
  let open Yojson.Safe.Util in
  let units = report :: (match member "libraries" report with `List l -> l | _ -> []) in
  let selection unit = match member "selection" unit with `Null -> None | s -> Some (to_string (member "unit" unit), s) in
  List.filter_map selection units

let target_json (report : Json.t) =
  let t = Target.of_report (Decode.report report) in
  let bits = Yojson.Safe.Util.member "intBits" report in
  `Assoc [ "intBits", bits; "arrayLimit", Json.whole t.array_limit; "minimum", Json.whole t.minimum; "maximum", Json.whole t.maximum ]

let json report (proof : Proof.t) =
  let contents = proof.contents in
  let calls = calls report contents in
  let in_group kind = List.filter (fun c -> group c = kind) calls in
  let section kind extra calls : Json.t =
    `Assoc ([ "calls", Json.object_ (call_json report) calls; "assumptions", Json.texts (assumptions kind calls) ] @ extra) in
  let section name kind extra = Json.nonempty name (section kind extra) (in_group kind) in
  let entry (name, e) : string * Json.t =
    let schedule = match e.schedule with None -> [] | Some (f, s) -> schedule_json report f s in
    name, `Assoc ([ "validator", Json.text e.validator; "worker", Json.text e.worker; "claim", Json.text e.claim ] @ schedule) in
  let machine = if contents.machine = [] then [] else
      [ "target", target_json report;
        "wraps", `List (List.map (fun (name, span) -> `Assoc [ "operation", Json.text name; "span", Json.span span ]) (wraps contents)) ] in
  let names f l = Json.texts (List.map (fun (g : func) -> g.name) (List.filter f l)) in
  let on_machine (g : func) = List.exists (fun (d : Resolved.definition) -> d.func.name = g.name) contents.machine in
  let every = functions contents.client in
  let groups =
    if contents.machine <> [] && not (List.for_all on_machine every) then
      [ "groups", `Assoc [ "machine", names on_machine every; "data", names (fun f -> not (on_machine f)) every ] ]
    else [] in
  let digest path = Json.text (Vox_system.Sha256.string (List.assoc path proof.files)) in
  let dependency declarations : Json.t = `Assoc (conditions declarations) in
  let selections = selections report in
  section "traversals" Traversals [] @ section "folds" Folds [] @ section "searches" Searches []
  @ section "parallel" Workers [ "scheduler", Json.texts contents.scheduler; "runtime", Json.texts (Vox_build.Runtime.linked report) ]
  @ conditions contents.client
  @ Json.nonempty "assertions" (Json.object_ (fun (name, spans) -> name, `List (List.map Json.span spans))) (checks contents)
  @ Json.nonempty "entryPoints" (Json.object_ entry) (entries contents)
  @ machine @ groups
  @ Json.optional "dependency" dependency contents.provider
  @ Json.nonempty "libraries" (Json.object_ (fun (unit, names) -> unit, Json.texts names)) (imports contents)
  @ Json.nonempty "assumes" (Json.object_ (fun (name, rules) -> name, Json.texts rules)) (assumes contents)
  @ Json.optional "offers" digest contents.offers
  @ Json.nonempty "relies" (Json.object_ (fun (unit, path) -> unit, digest path)) contents.relies
  @ Json.nonempty "proved" Json.texts contents.proved
  @ Json.nonempty "hypotheses" Json.texts contents.hypotheses
  @ Json.nonempty "written" (Json.object_ (fun (claim, (g : Vox_translate.Draft.t)) -> claim, Json.text g.statement)) contents.written
  @ Json.nonempty "selections" (fun l -> `Assoc l) selections
  @ if selections = [] || Yojson.Safe.Util.(member "selection" report = `Null) then []
  else Json.nonempty "linkRuntime" Json.texts (Vox_build.Runtime.linked report)
