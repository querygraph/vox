(* Parse only. Never evaluate the source supplied on standard input.
   Absolute byte offsets also work when a source has line directives. *)
open Parsetree

let rec identifier pattern =
  match pattern.ppat_desc with
  | Ppat_var id -> Some id
  | Ppat_constraint (p,_,_) -> identifier p
  | _ -> None

let rec callable expression =
  match expression.pexp_desc with
  | Pexp_function _ -> true
  | Pexp_constraint (e,_,_) | Pexp_coerce (e,_,_) | Pexp_newtype (_,_,e) -> callable e
  | _ -> false

let print_binding item =
  match item.pstr_desc with
  | Pstr_value (_,[binding]) when callable binding.pvb_expr ->
      Option.iter (fun (id : string Location.loc) ->
        Printf.printf "%d %d %d %d %s\n"
          item.pstr_loc.loc_start.pos_cnum item.pstr_loc.loc_end.pos_cnum
          id.loc.loc_start.pos_cnum id.loc.loc_end.pos_cnum id.txt)
        (identifier binding.pvb_pat)
  | _ -> ()

let () =
  let buf = Lexing.from_channel stdin in
  Location.init buf Sys.argv.(1);
  try List.iter print_binding (Parse.implementation buf)
  with exn -> Location.report_exception Format.err_formatter exn; exit 1
