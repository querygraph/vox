(* Which declaration of a library does each call mean? The compiler gave every value of the
   library's interface an identifier. Go by that, and never by the name alone. *)
open Program
module J = Yojson.Safe.Util

type call = { unit_name : string; name : string; uid : string; at : expr; args : expr list }

let calls declarations =
  let call e = match e.term with Import { unit_name; name; uid; args } -> Some { unit_name; name; uid; at = e; args } | _ -> None in
  List.concat_map (fun f -> List.filter_map call (expressions f)) (functions declarations)

(* The compilation unit of a file. *)
let unit_of file = String.capitalize_ascii (Filename.remove_extension file)

let undeclared ~file (report : Decode.report) uses =
  let check c =
    if not (List.mem c.unit_name (List.map unit_of uses)) then
      Issue.contract ~file c.at.span "%s calls %s.%s. Add %s.ml to the libraries it uses" file c.unit_name c.name
        (String.uncapitalize_ascii c.unit_name) in
  List.iter check (calls report.declarations);
  let known unit_name = List.mem unit_name (List.map unit_of uses) in
  match List.find_opt (fun (unit_name, _) -> not (known unit_name)) (Imported.units report.declarations) with
  | None -> ()
  | Some (unit_name, span) ->
    Issue.contract ~file span "%s uses a type of %s. Add %s.ml to the libraries it uses" file unit_name
      (String.uncapitalize_ascii unit_name)

(* Visit the calls into one library, each with its declaration in the library's interface.
   Return the functions that they use. Only an [idle] library may have none. *)
let operations ?(idle = false) ~file ~whole (caller : Decode.report) (library : Decode.report) =
  let field names json = List.fold_left (fun json name -> J.member name json) json names in
  let own = field [ "unit" ] library.compiled in
  let unit_name = J.to_string own in
  let same mine theirs = field mine caller.compiled = field theirs library.compiled in
  if not (same [ "imports"; unit_name ] [ "signature"; "digest" ]
          && same [ "interfaces"; unit_name ] [ "signature"; "interfaces"; unit_name ]
          && same [ "compiler" ] [ "compiler" ]) then
    failwith (Printf.sprintf "%s must import the checked %s interface" (J.to_string (field [ "unit" ] caller.compiled)) unit_name);
  let exported = match library.signature with Some s -> functions s.declarations | None -> [] in
  let outside name =
    match field [ "selection" ] library.compiled with
    | `Null -> false
    | selection ->
      let export e = J.member "name" e = `String name && J.member "included" e = `Bool false in
      List.exists export (match J.member "exports" selection with `List l -> l | _ -> []) in
  let bind c =
    match List.find_opt (fun (f : func) -> f.name = c.name) exported with
    | Some f when f.uid = c.uid -> f, c
    | None when outside c.name ->
      Issue.contract ~file c.at.span "%s.%s is exported but outside the proof. Include it in %s before calling it" unit_name c.name unit_name
    | _ -> Issue.contract ~file c.at.span "no matching declaration for %s.%s in the verified interface" unit_name c.name in
  let visit c =
    let f, _ = bind c in
    whole f c;
    f.name in
  let used = List.map visit (List.filter (fun c -> c.unit_name = unit_name) (calls caller.declarations)) in
  if used = [] && not (idle || caller.selected) then failwith (Printf.sprintf "no checked calls to %s" unit_name);
  List.filter (fun (f : func) -> List.mem f.name used) exported

let inputs c = List.map (fun (a : expr) -> a.ty) c.args

(* Every call has to be a full one, with one type for each type parameter. *)
let whole ~file (f : func) c =
  if Instance.arguments ~admissible:Fragment.scalar f (inputs c) c.at.ty = None then
    Issue.unsupported ~file c.at.span "expected a full, consistently typed call to %s.%s" c.unit_name f.name

(* A module takes a function as an argument only if it has no type parameters. *)
let monomorphic ~file (f : func) c =
  if f.arity > 0 || f.inputs <> inputs c || f.output <> c.at.ty then
    Issue.unsupported ~file c.at.span "expected a full call to a monomorphic %s.%s" c.unit_name f.name
