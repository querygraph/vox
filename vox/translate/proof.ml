(* The AnTT for one run of the kernels. *)
type t = {
  files : (string * string) list;
  targets : (string * string) list;  (* Each claim and the function that it is about. *)
  audit : Audit.statements -> unit;  (* Fail unless these say exactly what Vox claims. *)
}

(* Run the audit of one part on its own claims, without the prefix that they have here. *)
let part prefix audit statements =
  let own (claim, statement) =
    if String.starts_with ~prefix claim then Some (Audit.without prefix claim, statement) else None in
  audit (List.filter_map own statements)
