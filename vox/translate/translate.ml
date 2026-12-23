open Program

type proof = { files : (string * string) list; targets : (string * string) list }

type project = {
  file : string;
  report : Decode.report;
  uses : (string * string list) list;
  offered : bool;
  laws : string option;
}

(* The laws that the signature promises. *)
let required ~file (report : Decode.report) =
  let interface = Filename.remove_extension file ^ ".mli" in
  let law = function
    | Function_def { name; law = Some span; _ } -> Some ("law_" ^ name, (interface, span))
    | _ -> None in
  match report.signature with None -> [] | Some s -> List.filter_map law s.declarations

(* A library only computes. Its callers have the loops and the parallel calls. *)
let provider ~file (report : Decode.report) =
  let fail message =
    let place = match report.declarations with d :: _ -> Interface.place d | [] -> invalid_arg "Translate.provider" in
    Issue.unsupported ~file place message in
  let loops f = match traversal f with Some { operation = Parallel _; _ } | None -> false | Some _ -> true in
  if List.exists loops (functions report.declarations) then fail "put the immutable array traversal in the client";
  if Yojson.Safe.Util.member "parallel" report.compiled <> `Null then fail "put the parallel entry point in the client"

(* The declarations with their contracts, once settings and pools are out of the way. *)
let declarations ~file report =
  let prepared = Settings.prepare ~file (Interface.visible ~file report) in
  Interface.bind ~file ~machine:(Fragment.uses_machine prepared) prepared

(* Libraries of plain data have a simpler protocol, without machine integers. *)
let plain ~(report : Decode.report) body every =
  let parallel = Yojson.Safe.Util.member "parallel" report.compiled <> `Null in
  let scalar = function Function_def f -> Fragment.scalar_function f | Data_type _ -> false in
  let data = parallel && not (List.for_all scalar (body @ every)) in
  let ruled = List.exists (fun f -> f.rules <> []) (functions (body @ every)) in
  let machine = Fragment.uses_machine every in
  not (Fragment.uses_machine body || machine || ruled) || (data && not machine)

(* Give each module only the libraries that it names itself. *)
let link { file; report; uses; _ } body =
  let named file = Option.value (List.assoc_opt file uses) ~default:[] in
  let read (library : Decode.report) =
    let file = String.uncapitalize_ascii (Yojson.Safe.Util.(to_string (member "unit" library.compiled))) ^ ".ml" in
    file, library, declarations ~file library in
  let saved = List.map read report.libraries in
  List.iter (fun (file, library, _) -> Links.undeclared ~file library (named file)) saved;
  Links.undeclared ~file report (named file);
  let below file caller found =
    let find name =
      let _, library, _ = List.find (fun (file, _, _) -> file = name) saved in
      Links.check ~file caller library;
      List.assoc name found in
    List.map find (named file) in
  let add found (file, library, declarations) =
    (file, Machine_module.library ~libraries:(below file library found) ~file library declarations) :: found in
  let every = List.concat_map (fun (_, _, declarations) -> declarations) saved in
  if plain ~report body every then raise Resolve.Later;
  below file report (List.fold_left add [] saved)

let translate ~cases ({ file; report; offered; laws; _ } as project) =
  let declarations = declarations ~file report in
  let required = required ~file report in
  let translated () =
    if report.libraries <> [] then
      Machine_module.translate ~libraries:(link project declarations) ~offered ~file ~cases ~laws ~required report declarations
    else if Fragment.uses_machine declarations then begin
      if offered then provider ~file report;
      Machine_module.translate ~offered ~file ~cases ~laws ~required report declarations
    end
    else Data_module.translate ~file ~laws ~cases ~required declarations in
  match translated () with
  | files, targets -> Some { files; targets }
  | exception Resolve.Later -> None
