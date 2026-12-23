(* The functions of a file, from OxCaml's own parser. This works on a file that doesn't type check
   yet, and never runs any of it. *)
open Parsetree

type found = { name : string; bytes : int * int; name_bytes : int * int }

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

let bytes (loc : Location.t) = loc.loc_start.pos_cnum, loc.loc_end.pos_cnum

(* The names of the modules around an item come first, as in Color.next. *)
let rec bindings around item =
  match item.pstr_desc with
  | Pstr_value (_, [ b ]) when callable b.pvb_expr ->
    let found (id : string Location.loc) =
      { name = String.concat "." (around @ [ id.txt ]); bytes = bytes item.pstr_loc; name_bytes = bytes id.loc } in
    Option.to_list (Option.map found (identifier b.pvb_pat))
  | Pstr_module { pmb_name = { txt = Some name; _ }; pmb_expr; _ } -> inside (around @ [ name ]) pmb_expr
  | _ -> []

and inside around m =
  match m.pmod_desc with
  | Pmod_structure items -> List.concat_map (bindings around) items
  | Pmod_constraint (m, _, _) -> inside around m
  | _ -> []

let read ~file text =
  let buffer = Lexing.from_string text in
  Location.init buffer file;
  match Parse.implementation buffer with
  | items -> List.concat_map (bindings []) items
  | exception error ->
    let message = Buffer.create 200 in
    let out = Format.formatter_of_buffer message in
    Location.report_exception out error;
    Format.pp_print_flush out ();
    Vox_build.Messages.typing file (Buffer.contents message)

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
