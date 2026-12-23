(* What other files can't see. If a signature only says [type t], then the proof still looks at the
   type behind it, but no other file can write such a value down. A counterexample then can't be
   run, and has to say that maybe no program makes this value. *)
type t = {
  types : Path.t list;  (* The abstract types, and every type with one inside. *)
  values : (string * bool) list;  (* Each value that others see. Does its type have one of those? *)
}

let mentions names types ty =
  let found = ref false and seen = Hashtbl.create 16 in
  let rec visit ty =
    if not (Hashtbl.mem seen (Types.get_id ty)) then begin
      Hashtbl.add seen (Types.get_id ty) ();
      (match Types.get_desc ty with
      | Tconstr (path,_,_) when List.exists (Path.same (Submodules.ty names path)) types -> found := true
      | _ -> ());
      Btype.iter_type_expr visit ignore ty
    end in
  visit ty;
  !found

(* [known] are the hidden types of the libraries. *)
let scan ~known ~libraries unit_name items =
  let names = Submodules.seen ~libraries unit_name items in
  let rec flat = function
    | item :: rest ->
        (match Submodules.compiled item with Submodules.Module (_,items) -> flat items | _ -> [item]) @ flat rest
    | [] -> [] in
  let items = flat items in
  let hidden types (d : Types.type_declaration) =
    let inside = ref false in
    let visit ty = if mentions names types ty then inside := true in
    Btype.iter_type_expr_kind visit d.type_kind;
    Option.iter visit d.type_manifest;
    !inside || (match d.type_kind,d.type_manifest with Type_abstract _,None -> true | _ -> d.type_private = Private) in
  (* Types can need each other in any order. *)
  let rec close types =
    let add types = function
      | Types.Sig_type (id,d,_,_) ->
          let path = Submodules.ty names (Pident id) in
          if not (List.exists (Path.same path) types) && hidden types d then path :: types else types
      | _ -> types in
    let more = List.fold_left add types items in
    if List.length more = List.length types then types else close more in
  let types = close known in
  let value = function
    | Types.Sig_value (id,v,_) -> Some (Path.last (Submodules.value names (Pident id)),mentions names types v.val_type)
    | _ -> None in
  {types; values=List.filter_map value items}

(* What others see of a module that uses these libraries. The reader changes types later, so look
   at them before that. *)
let seen ~libraries unit_name items =
  let library known (unit_name,interface) =
    (scan ~known ~libraries unit_name (fst (Submodules.interface interface))).types in
  scan ~known:(List.fold_left library [] libraries) ~libraries unit_name items

(* Which functions can no other file call with a value of its own? [inside] is without the [.mli]. *)
let report ~inside ~signature functions : (string * Reader_json.t) list =
  let reach name =
    let hides {values;_} = List.assoc_opt name values = Some true in
    if hides inside || Option.fold ~none:false ~some:hides signature then Some (name,`String "abstract")
    else if not (List.mem_assoc name inside.values) then Some (name,`String "private")
    else None in
  match List.filter_map reach functions with [] -> [] | found -> ["reach",`Assoc found]
