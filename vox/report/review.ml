(* Everything that a public promise means: the typed definitions of its predicates, and of all
   that they use. A person approves the digest of this. The format is shared by all versions, so
   an approved rule stays approved until its meaning changes. *)
open Vox_translate
open Program
module J = Yojson.Safe.Util

type t = { digest : string; contract : Yojson.Safe.t }

type unit_ = { report : Yojson.Safe.t; functions : func list; types : (string * Yojson.Safe.t) list }

let name_of j = J.to_string (J.member "name" j)
let items field j = match J.member field j with `List l -> l | _ -> []
let kind d = J.to_string (J.member "kind" d)

let read (source, report) =
  let types = List.filter (fun d -> kind d <> "function") (items "declarations" report) in
  J.to_string (J.member "unit" report),
  { report; functions = functions (Translate.declarations ~file:source (Decode.report report));
    types = List.map (fun d -> name_of d, d) types }

let given = [ "int"; "bool"; "iarray"; "option"; "list" ]

(* What the type of a function consists of. *)
let shape = [ "arity"; "inputs"; "output"; "scheduleLabels" ]

(* [file] is where [subject], such as [Timeline.advance], is defined. *)
let describe ~file ~report subject : t =
  let source library = String.uncapitalize_ascii (J.to_string (J.member "unit" library)) ^ ".ml" in
  let units = List.map (fun l -> read (source l, l)) (items "libraries" report) @ [ read (file, report) ] in
  let split name = match String.split_on_char '.' name with [ a; b ] -> a, b | _ -> invalid_arg "Review.describe" in
  let own_unit, own_name = split subject in
  let own = List.assoc own_unit units in
  let f = List.find (fun (f : func) -> f.name = own_name) own.functions in
  let fail message = raise (Issue.Found { file; span = f.span; code = "V306"; category = "contract"; message = Printf.sprintf "cannot review %s. %s" subject message }) in
  let definitions = Hashtbl.create 16 and types = Hashtbl.create 16 and pending = Queue.create () in
  (* A recursive definition names the same entry, so each is described once. *)
  let need table key describe =
    if not (Hashtbl.mem table key) then begin
      Hashtbl.replace table key `Null;
      Queue.add (fun () -> Hashtbl.replace table key (describe key)) pending
    end in
  let compiled key =
    let unit_name, name = split key in
    let same d = kind d = "function" && name_of d = name in
    match List.assoc_opt unit_name units with
    | Some u -> Option.map (fun d -> d, List.find (fun (f : func) -> f.name = name) u.functions) (List.find_opt same (items "declarations" u.report))
    | None -> None in
  let missing key = fail ("Missing checked definition for " ^ key) in
  let rec family unit_name name =
    let key = if String.contains name '.' then name else unit_name ^ "." ^ name in
    let u, plain = split key in
    match Option.bind (List.assoc_opt u units) (fun u -> List.assoc_opt plain u.types) with
    | Some d ->
      let variant c : Yojson.Safe.t = `List [ J.member "name" c; term u (J.member "fields" c) ] in
      let describe _ : Yojson.Safe.t =
        `Assoc [ "arity", J.member "arity" d; "labels", `List (List.map (J.member "name") (items "labels" d));
                 "constructors", `List (List.map variant (items "constructors" d)) ] in
      need types key describe
    | None -> if not (List.mem name given) then fail ("Missing type declaration for " ^ key)

  (* Follow a call or a rule to its definition. The compiler's identifier has to agree. *)
  and link ?uid unit_name name =
    let key = unit_name ^ "." ^ name in
    (match compiled key, uid with
     | Some (d, _), Some uid when J.member "uid" d <> uid -> missing key
     | Some _, _ -> ()
     | None, _ -> missing key);
    need definitions key definition;
    key

  and import node =
    let unit_name = J.to_string (J.member "unit" node) and name = name_of node in
    let key = unit_name ^ "." ^ name in
    let exported d = kind d = "function" && name_of d = name && J.member "uid" d = J.member "uid" node in
    match List.assoc_opt unit_name units with
    | Some u when List.exists exported (items "declarations" (J.member "signature" u.report)) -> ignore (link unit_name name)
    | _ -> missing key

  (* Keep what an expression means, and leave out where it is and how its variables are called. *)
  and term unit_name (node : Yojson.Safe.t) : Yojson.Safe.t =
    match node with
    | `List (`String "data" :: `String name :: _ as parts) -> family unit_name name; `List (List.map (term unit_name) parts)
    | `List parts -> `List (List.map (term unit_name) parts)
    | `Assoc fields ->
      let has name = List.mem_assoc name fields in
      let op = match J.member "op" node with `String op -> op | _ -> "" in
      let ignored =
        match op with
        | "import" -> import node; [ "uid" ]
        | "call" | "reference" -> ignore (link ~uid:(J.member "uid" node) unit_name (name_of node)); [ "uid" ]
        | "field" -> [ "uid" ]
        (* The test is a part of the rule. This is only where to report a problem. *)
        | "assert" | "unreachable" -> [ "check" ]
        | "tabulate" when has "storage" -> [ "uid" ]
        | "fold" when has "cell" -> [ "uid" ]
        | "apply" -> fail "An application of a callback has no captured definition"
        | "bind" -> [ "name" ]
        | _ -> [] in
      let field (name, value) =
        if List.mem name ("span" :: ignored) then None
        else if List.mem name [ "wrap"; "storage"; "cell" ] then Some (name, `Bool true)
        else Some (name, term unit_name value) in
      `Assoc (List.filter_map field fields)
    | plain -> plain

  and parts unit_name names d =
    let part name = Option.map (fun value -> name, term unit_name value) (List.assoc_opt name (J.to_assoc d)) in
    List.filter_map part names

  and condition unit_name (r : rule) : Yojson.Safe.t =
    let target = link unit_name r.predicate in
    let types = List.map (fun t -> term unit_name (Json.ty t)) (Option.value r.types ~default:[]) in
    `Assoc [ "target", `String target; "types", `List types ]

  and definition key : Yojson.Safe.t =
    let unit_name, _ = split key in
    let d, f = match compiled key with Some found -> found | None -> missing key in
    let requires = match rule Requires f with Some r -> [ "requires", condition unit_name r ] | None -> [] in
    `Assoc (parts unit_name (shape @ [ "recursive"; "params"; "body"; "cases" ]) d @ requires) in
  let clause kind = Option.map (fun r -> Functions.label kind, condition own_unit r) (rule kind f) in
  let clauses = List.filter_map clause (Requires :: Functions.results) in
  let clauses = clauses @ if f.check <> None then [ "check", `String (link own_unit own_name) ] else [] in
  let d = match compiled subject with Some (d, _) -> d | None -> missing subject in
  let signature = `Assoc (parts own_unit shape d) in
  while not (Queue.is_empty pending) do (Queue.pop pending) () done;
  let all table = `Assoc (List.sort compare (List.of_seq (Hashtbl.to_seq table))) in
  let contract : Yojson.Safe.t =
    `Assoc
      [ "format", `String "vox-contract-1"; "function", `String subject;
        "machine", `Assoc [ "intBits", J.member "intBits" report; "arrayLimit", J.member "arrayLimit" report ];
        "signature", signature; "promise", (match Functions.promise f with Some p -> `String p | None -> `Null);
        "clauses", `Assoc clauses; "definitions", all definitions; "types", all types ] in
  { digest = Vox_system.Canonical.digest contract; contract }
