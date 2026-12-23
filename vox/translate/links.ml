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
  List.iter check (calls report.declarations)

(* The calls into one library, each with its declaration in the library's interface. *)
let bindings ~file (caller : Decode.report) (library : Decode.report) =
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
  List.map bind (List.filter (fun c -> c.unit_name = unit_name) (calls caller.declarations))

(* Every call has to be a full one, with one type for each type parameter. *)
let check ~file (caller : Decode.report) (library : Decode.report) =
  let unit_name = J.to_string (J.member "unit" library.compiled) in
  let found = bindings ~file caller library in
  let whole ((f : func), c) =
    let inputs = List.map (fun (a : expr) -> a.ty) c.args in
    if Instance.arguments ~admissible:Fragment.scalar f inputs c.at.ty = None then
      Issue.unsupported ~file c.at.span "expected a full, consistently typed call to %s.%s" unit_name f.name in
  List.iter whole found;
  if found = [] && not caller.selected then failwith (Printf.sprintf "no checked calls to %s" unit_name)
