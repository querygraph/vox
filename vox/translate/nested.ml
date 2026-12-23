(* A type can contain a list of its own values, as in

     type tree = Node of int * tree list

   AnTT takes a type inside its own definition only as a whole field. So here the list becomes a
   type of its own, and the two need each other:

     Node : ℤ → tree·list → tree
     tree·nil : tree·list
     tree·cons : tree → tree·list → tree·list

   The same goes for an option, a tuple or another declared type around it. The reader writes a
   function such as [List.map] out for each use, so those that follow the list already have a
   definition of their own. *)
open Program

(* [whole] is the type that [data] stands for. *)
type made = { whole : ty; data : data; tags : (string * string) list }

let contains d = Fragment.exists_type (function Data (name, _) -> name = d.data_name | _ -> false)
let word = function "[]" -> "nil" | "::" -> "cons" | "" -> "make" | tag -> tag

let arguments made ty = Instance.matching ~arity:made.data.data_arity [ made.whole ] [ ty ]

(* The type to use instead of [ty]. *)
let rec change all ty =
  let find made = Option.map (fun args -> Data (made.data.data_name, List.map (change all) args)) (arguments made ty) in
  match List.find_map find all with
  | Some ty -> ty
  | None ->
    match ty with
    | Param _ | Capability _ -> ty
    | Data (name, args) -> Data (name, List.map (change all) args)
    | Arrow parts -> Arrow (List.map (change all) parts)
    | Tuple parts -> Tuple (List.map (change all) parts)

(* The types that the fields of [d] need. *)
let types ~file declared d =
  let made : (string * made) list ref = ref [] in
  let refuse span =
    Issue.unsupported ~file span "Vox can't check %s inside this type yet. Put it in a list, an option or a tuple" (Text.dotted d.data_name) in
  let rec field span ty =
    match ty with
    | Data (name, args) when name = d.data_name -> if List.exists (contains d) args then refuse span
    | ty -> if contains d ty then make span ty
  and make span ty =
    if not (List.exists (fun (_, m) -> arguments m ty <> None) !made) then begin
      (* A type that changes its arguments on the way down has no end. *)
      if List.length !made > 20 then refuse span;
      let kind, (container : data), args = match ty with
        | Data ("option", args) -> "option", Layouts.option, args
        | Data ("list", args) -> "list", Layouts.list, args
        | Tuple parts -> "tuple", { (Layouts.tuple (List.length parts)) with record = None }, parts
        | Data (name, args) ->
          (match List.find_opt (fun c -> c.data_name = name) declared with
           | Some c -> name, c, args
           | None -> refuse span)
        | _ -> refuse span in
      let same = List.length (List.filter (fun (k, _) -> k = kind) !made) in
      let own name = String.concat Text.inner_dot [ d.data_name; name ] ^ (if same = 0 then "" else string_of_int (same + 1)) in
      let variant v = { variant = own (word v.variant); fields = List.map (Instance.apply args) v.fields; variant_span = span } in
      let data = { container with data_name = own kind; data_arity = d.data_arity; data_span = d.data_span; owner = d.owner;
                                  data_public = d.data_public; variants = List.map variant container.variants } in
      made := (kind, { whole = ty; data; tags = List.map (fun v -> v.variant, own (word v.variant)) container.variants }) :: !made;
      List.iter (fun v -> List.iter (field span) v.fields) data.variants
    end in
  List.iter (fun v -> List.iter (field v.variant_span) v.fields) d.variants;
  List.rev_map snd !made

let needed declared name = List.exists (fun d -> d.data_name = name && types ~file:"" declared d <> []) declared

(* The declarations without such types, where [declared] can also have those of other modules. *)
let declarations ~file all =
  let declared = data_types all in
  let found = List.map (fun d -> d, types ~file declared d) declared in
  match List.concat_map snd found with
  | [] -> all
  | made ->
    let find ty = List.find_opt (fun m -> arguments m ty <> None) made in
    let constructor m tag = { family = m.data.data_name; tag = List.assoc tag m.tags } in
    let r =
      { Rename.nothing with
        ty = change made;
        constructor = (fun ty c -> match find ty with Some m -> constructor m c.tag | None -> c);
        tuple = (fun ty -> Option.map (fun m -> constructor m "") (find ty)) } in
    let variant v = { v with fields = List.map (change made) v.fields } in
    let add declaration =
      let own = match declaration with
        | Data_type d -> List.map (fun m -> Data_type { m.data with variants = List.map variant m.data.variants }) (List.assq d found)
        | Function_def _ -> [] in
      Rename.declaration r declaration :: own in
    List.concat_map add all
