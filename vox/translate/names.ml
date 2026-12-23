(* Source names become AnTT names, so they must be simple and distinct. *)
open Program

let reserved =
  List.concat_map (fun (a, b) -> [ a; b ]) (Spelling.types @ Spelling.constructors)
  @ [ "iarray"; "cond"; "not"; "yes"; "no"; "refl"; "Prim"; "Type"; "pub"; "abbrev"; "data"; "mod"; "where";
      "elim"; "use"; "from"; "mutual"; "record"; "axiom"; "infix"; "prefix"; "postfix"; "open" ]

let simple name =
  let letter c = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') in
  name <> "" && letter name.[0]
  && String.for_all (fun c -> letter c || (c >= '0' && c <= '9') || c = '_') name

(* Check the declarations one after another. [taken] has the names of generated code. *)
let checker ~file ~taken =
  let seen = Hashtbl.create 64 in
  let take name = Hashtbl.replace seen name () in
  List.iter take taken;
  let declare (name, span) =
    if Hashtbl.mem seen name || not (simple name) then
      Issue.unsupported ~file span "choose a distinct, unreserved name for %s using letters, digits and _" name;
    take name in
  function
  | Function_def f -> declare (f.name, f.span)
  | Data_type d ->
    declare (d.data_name, d.data_span);
    List.iter (fun v -> declare (v.variant, v.variant_span)) d.variants
