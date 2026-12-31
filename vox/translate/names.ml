(* Source names become AnTT names, so they must be simple and distinct. *)
open Program

(* The words that AnTT keeps for itself: RESERVED in antt/crates/antt-elab/src/token.rs of Rattle, at the revision
   that Vox pins. Those that OxCaml keeps as well can't name anything in a program, and are left out. [dev words]
   compares this list with that file. *)
let words =
  [ "abbrev"; "axiom"; "coe"; "com"; "data"; "deriving"; "elim"; "fcoe"; "hcom"; "infix"; "infixl"; "infixr"; "mutual";
    "package"; "pub"; "record"; "ruleset"; "tcoe"; "Type"; "unfold"; "unfoldable"; "unfolding"; "use"; "where" ]

(* With them, the names that generated code uses for itself. [from] begins a line of its own kind in AnTT. *)
let reserved =
  List.map snd (Spelling.types @ Spelling.constructors)
  @ [ "iarray"; "Unit"; "tt"; "cond"; "not"; "yes"; "no"; "refl"; "Prim"; "mod"; "from"; "prefix"; "postfix"; "open" ]
  @ words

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
    if List.mem name words then fail "choose another name for %s, because AnTT keeps this word for itself";
    if Hashtbl.mem seen name then fail "choose another name for %s, because the proof already uses this one";
    take name in
  function
  | Function_def f -> declare (f.name, f.span)
  | Data_type d ->
    declare (d.data_name, d.data_span);
    List.iter (fun v -> declare (v.variant, v.variant_span)) d.variants

(* A constructor such as [List] has the name of something that the proof imports, and one such as [None] a name
   that Vox spells in its own way for an option. It becomes [json·List], after its type. *)
let clear family tag =
  if List.mem tag reserved || List.mem_assoc tag Spelling.constructors then family ^ Text.inner_dot ^ tag else tag

let distinct declarations =
  let own = List.map (fun d -> d.data_name) (data_types declarations) in
  let constructor _ (c : constructor) = if List.mem c.family own then { c with tag = clear c.family c.tag } else c in
  List.map (Rename.declaration { Rename.nothing with constructor }) declarations

(* Each constructor that gets another name: that name, its type and the name that it had. *)
let changed declarations =
  let change d v = match clear d.data_name v.variant with tag when tag <> v.variant -> Some (tag, (d, v.variant)) | _ -> None in
  List.concat_map (fun d -> List.filter_map (change d) d.variants) (data_types declarations)
