(* The functions of a file, from OxCaml's own parser. This works on a file that doesn't type check
   yet, and never runs any of it. *)
open Parsetree

type found = {
  name : string;
  bytes : int * int;
  name_bytes : int * int;
  lines : int * int;
  rules : (string * string option) list;  (* Each rule's kind, and the function that it names. *)
}

let rec identifier pattern =
  match pattern.ppat_desc with
  | Ppat_var id -> Some id
  | Ppat_constraint (p, _, _) -> identifier p
  | _ -> None

let rec callable expression =
  match expression.pexp_desc with
  | Pexp_function _ -> true
  | Pexp_constraint (e, _, _) | Pexp_coerce (e, _, _) | Pexp_newtype (_, _, e) -> callable e
  | _ -> false

let lines (loc : Location.t) = loc.loc_start.pos_lnum, loc.loc_end.pos_lnum

(* The rules of one definition, as its author wrote them. The reader checks that they make sense. *)
let rules attributes =
  let rule (a : attribute) =
    let name = match a.attr_payload with
      | PStr [ { pstr_desc = Pstr_eval ({ pexp_desc = Pexp_ident { txt; _ }; _ }, _); _ } ] -> Some (String.concat "." (Longident.flatten txt))
      | _ -> None in
    match String.split_on_char '.' a.attr_name.txt with
    | [ "vox"; ("requires" | "ensures" | "ensures_each" | "same_as" | "invariant" | "step" | "first" | "test" | "check" | "law" as key) ] -> Some (key, name)
    | _ -> None in
  List.filter_map rule attributes

let bytes (loc : Location.t) = loc.loc_start.pos_cnum, loc.loc_end.pos_cnum

(* The names of the modules around an item come first, as in Color.next. *)
let rec bindings around item =
  match item.pstr_desc with
  | Pstr_value (_, group) ->
    let found b =
      (* The first of a group, or the only one, starts at its [let]. *)
      let loc = if group = [ b ] then item.pstr_loc else b.pvb_loc in
      let named (id : string Location.loc) =
        { name = String.concat "." (around @ [ id.txt ]); bytes = bytes loc; name_bytes = bytes id.loc; lines = lines loc; rules = rules b.pvb_attributes } in
      if callable b.pvb_expr then Option.map named (identifier b.pvb_pat) else None in
    List.filter_map found group
  | Pstr_module { pmb_name = { txt = Some name; _ }; pmb_expr; _ } -> inside (around @ [ name ]) pmb_expr
  | _ -> []

and inside around m =
  match m.pmod_desc with
  | Pmod_structure items -> List.concat_map (bindings around) items
  | Pmod_constraint (m, _, _) -> inside around m
  | _ -> []

(* The rules that an interface adds. *)
let rec stated around item =
  match item.psig_desc with
  | Psig_value v -> [ String.concat "." (around @ [ v.pval_name.txt ]), rules v.pval_attributes ]
  | Psig_module { pmd_name = { txt = Some name; _ }; pmd_type = { pmty_desc = Pmty_signature s; _ }; _ } ->
    List.concat_map (stated (around @ [ name ])) s.psg_items
  | _ -> []

let parsed ~file parse text =
  let buffer = Lexing.from_string text in
  Location.init buffer file;
  match parse buffer with
  | tree -> tree
  | exception error ->
    let message = Buffer.create 200 in
    let out = Format.formatter_of_buffer message in
    Location.report_exception out error;
    Format.pp_print_flush out ();
    Vox_build.Messages.typing file (Buffer.contents message)

let read ~file ?interface text =
  let found = List.concat_map (bindings []) (parsed ~file Parse.implementation text) in
  let added = match interface with
    | None -> []
    | Some text -> List.concat_map (stated []) (parsed ~file:(file ^ "i") Parse.interface text).psg_items in
  List.map (fun f -> { f with rules = f.rules @ Option.value (List.assoc_opt f.name added) ~default:[] }) found

let json ~path ~file text : Yojson.Safe.t =
  let pair (a, b) : Yojson.Safe.t = `List [ `Int a; `Int b ] in
  let one f : Yojson.Safe.t = `Assoc [ "name", `String f.name; "bytes", pair f.bytes; "nameBytes", pair f.name_bytes ] in
  let project =
    match Vox_build.Manifest.find (Filename.dirname path) with
    | None -> []
    | Some plan ->
      let target = List.find_opt (fun m -> Vox_build.Project.name m = file) plan.targets in
      let libraries = Option.fold ~none:[] ~some:Vox_build.Project.closure target in
      ("manifest", `String plan.digest)
      :: Vox_report.Json.(nonempty "using" texts) (List.map Vox_build.Project.name libraries) in
  `Assoc
    ([ "format", `String "vox-functions-1"; "proof", `Bool false; "source", `String (Vox_system.Sha256.string text);
       "file", `String file; "functions", `List (List.map one (read ~file text)) ] @ project)
