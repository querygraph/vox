(* Which claims are about which function, and what a function promises. *)
open Vox_translate
open Program

type origin =
  | Generated
  | Author of { file : string; span : Issue.span }  (* Somebody wrote the proof in this file. *)

type claim = {
  claim : string;
  kind : string;
  origin : origin;
  using : string option;  (* The other claim that it applies. *)
  route : (string * string) option;  (* The validator and the worker of a validated entry. *)
}

type row = { func : string; span : Issue.span; public : bool; lifted : bool; outside : bool; promise : string option; claims : claim list }
type role = Client | Provider
type unit_ = { file : string; role : role; unit_name : string; rows : row list }

(* What each kind of claim is called. An exact goal that Vox states and a law that its author
   states are different things, although a person proved both. *)
let labels =
  [ "safe", "safety"; "check", "property"; "contract", "contract"; "entry", "validated entry"; "calls", "call conditions";
    "linked", "instantiated law"; "keeps", "rule for callers"; "proof", "exact goal"; "law", "author's law";
    "lifted", "batch property" ]

(* {1 Promises} *)

(* These say something about the result. The others only help to prove it. *)
let results = [ Ensures; Ensures_each; Same_as; First; Test ]
let label kind = List.assoc kind rule_kinds

let promise f =
  let f = stated f in
  let needs = match rule Requires f with Some r -> [ "requires"; r.predicate ] | None -> [] in
  let says kind = Option.map (fun r -> [ label kind; r.predicate ]) (rule kind f) in
  let result = if f.check <> None then Some [ "check" ] else List.find_map says results in
  Option.map (fun result -> String.concat " " (needs @ result)) result

(* {1 Claims} *)

let after prefix text =
  if String.starts_with ~prefix text then
    Some (String.sub text (String.length prefix) (String.length text - String.length prefix))
  else None

(* The claims about what the function does. The others are about its calls, or were written for another proof. *)
let direct row = List.filter (fun c -> not (List.mem c.kind [ "law"; "calls" ])) row.claims

(* The function that a claim is about, and which of the two modules has it. *)
let subject claim target =
  match after "Link.Provider.Code." target, after "Client." target with
  | Some name, _ -> Provider, name
  | None, Some name -> Client, name
  | None, None -> (if String.starts_with ~prefix:"Provider." claim then Provider else Client), target

let last_part claim = List.hd (List.rev (String.split_on_char '.' claim))

(* The functions that the author left out of the proof. *)
let outside report =
  let open Yojson.Safe.Util in
  match member "selection" report with
  | `Null -> []
  | selection ->
    let exports = List.map (fun e -> to_string (member "name" e)) (match member "exports" selection with `List l -> l | _ -> []) in
    let row item =
      if member "kind" item <> `String "function" then None
      else
        let func = to_string (member "name" item) in
        let public = member "signature" report = `Null || List.mem func exports in
        Some { func; span = Decode.span (member "span" item); public; lifted = false; outside = true; promise = None; claims = [] } in
    List.filter_map row (to_list (member "outside" selection))

let units (checked : Vox_build.Checked.t) =
  let { Vox_build.Checked.project; proof; report; sources; _ } = checked in
  let contents = proof.contents in
  let entries = Facts.entries contents in
  let mappings = List.map (fun (c : Facts.call) -> c.func.name, c.mapping) (Facts.calls report contents) in
  let fail claim = failwith ("unrecognized proof target " ^ claim) in
  let describe file claim name =
    let leaf = last_part claim in
    let kind = match String.index_opt leaf '_' with Some i -> String.sub leaf 0 i | None -> fail claim in
    if leaf <> kind ^ "_" ^ name || not (List.mem_assoc kind labels) then fail claim;
    let route, using =
      match kind with
      | "entry" ->
        let e = List.assoc name entries in
        if not (List.mem_assoc e.claim proof.targets) then failwith ("missing checked worker for " ^ claim);
        Some (e.validator, e.worker), Some e.claim
      | "lifted" ->
        let via = "proof_" ^ Option.get (List.assoc name mappings) in
        if not (List.mem_assoc via proof.targets) then failwith ("missing element theorem for " ^ claim);
        None, Some via
      | _ -> None, None in
    let origin =
      if kind <> "proof" && kind <> "law" then Generated
      else
        let laws = Laws.file file in
        let requests = Laws.requests (Option.value (List.assoc_opt laws sources) ~default:"") in
        match List.find_opt (fun (r : Laws.request) -> r.claim = leaf) requests with
        | Some r -> Author { file = laws; span = r.span }
        | None -> failwith ("missing source for " ^ claim) in
    { claim; kind; origin; using; route } in
  let unit_ role file report declarations =
    let about (claim, target) =
      if List.mem claim contents.scheduler then None
      else
        let r, name = subject claim target in
        if r = role then Some (name, describe file claim name) else None in
    let claims = List.filter_map about proof.targets in
    let functions = functions declarations in
    List.iter (fun (name, c) -> if not (List.exists (fun (f : func) -> f.name = name) functions) then fail c.claim) claims;
    let row (f : func) =
      let own = List.filter_map (fun (name, c) -> if name = f.name then Some c else None) claims in
      (* If the author stated no rule, what Vox found out about the result is a part of the safety. *)
      let shown c = if c.kind = "contract" && (stated f).rules = [] then { c with kind = "safe" } else c in
      let own = List.map shown own in
      { func = f.name; span = f.span; public = f.public; lifted = f.inside <> None; outside = false; promise = promise f; claims = own } in
    let rows = List.map row functions @ outside report in
    let rows = if Yojson.Safe.Util.member "selection" report = `Null then rows else List.stable_sort (fun a b -> compare a.span b.span) rows in
    { file; role; unit_name = Yojson.Safe.Util.(to_string (member "unit" report)); rows } in
  let client = unit_ Client (Vox_build.Project.name project) report contents.client in
  match contents.provider, Vox_build.Project.closure project, Yojson.Safe.Util.member "libraries" report with
  | None, _, _ -> [ client ]
  | Some declarations, [ library ], `List [ compiled ] ->
    [ unit_ Provider (Vox_build.Project.name library) compiled declarations; client ]
  | Some _, _, _ -> failwith "expected one library of plain data"

let json u : Json.t =
  let claim c : Json.t =
    let origin = match c.origin with
      | Generated -> [ "origin", Json.text "generated" ]
      | Author { file; span } -> [ "origin", Json.text "companion"; "file", Json.text file; "span", Json.span span ] in
    let route = match c.route with None -> [] | Some (v, w) -> [ "validator", Json.text v; "worker", Json.text w ] in
    `Assoc ([ "claim", Json.text c.claim; "kind", Json.text c.kind ] @ origin @ route @ Json.optional "using" Json.text c.using) in
  let row r : Json.t =
    `Assoc
      ([ "name", Json.text r.func; "span", Json.span r.span; "public", `Bool r.public; "claims", `List (List.map claim r.claims) ]
       @ Json.optional "promise" Json.text r.promise @ if r.outside then [ "outside", `Bool true ] else []) in
  `Assoc
    [ "file", Json.text u.file; "role", Json.text (match u.role with Client -> "client" | Provider -> "provider");
      "unit", Json.text u.unit_name; "functions", `List (List.map row u.rows) ]
