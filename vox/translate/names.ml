(* Source names become AnTT names, so they must be simple and distinct. *)
open Program

let reserved =
  List.map snd (Spelling.types @ Spelling.constructors)
  @ [ "iarray"; "Unit"; "tt"; "cond"; "not"; "yes"; "no"; "refl"; "Prim"; "Type"; "pub"; "abbrev"; "data"; "mod"; "where";
      "elim"; "use"; "from"; "mutual"; "record"; "axiom"; "infix"; "prefix"; "postfix"; "open" ]

let simple name =
  let letter c = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') in
  name <> "" && letter name.[0]
  && String.for_all (fun c -> letter c || (c >= '0' && c <= '9') || c = '_' || c = '\'') name

(* Check the declarations one after another. [taken] has the names of generated code. *)
let checker ~file ~taken =
  let seen = Hashtbl.create 64 in
  let take name = Hashtbl.replace seen name () in
  List.iter take taken;
  let declare (name, span) =
    let fail message = Issue.unsupported ~file span message name in
    if not (List.for_all simple (Text.path name)) then fail "start the name %s with a letter, and use only the letters a to z, digits, _ and '";
    if Hashtbl.mem seen name then fail "choose another name for %s, because the proof already uses this one";
    take name in
  function
  | Function_def f -> declare (f.name, f.span)
  | Data_type d ->
    declare (d.data_name, d.data_span);
    List.iter (fun v -> declare (v.variant, v.variant_span)) d.variants

(* A constructor such as [List] has the name of something that the proof imports. It becomes
   [json·List], after its type. *)
let distinct declarations =
  let own = List.map (fun d -> d.data_name) (data_types declarations) in
  let constructor _ (c : constructor) =
    if List.mem c.family own && List.mem c.tag reserved then { c with tag = c.family ^ Text.inner_dot ^ c.tag } else c in
  List.map (Rename.declaration { Rename.nothing with constructor }) declarations
