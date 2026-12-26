(* A source selection limits the proof, never the compilation.
   Follow CMT identities from explicit roots, in reverse source order.
   Top-level calls can refer only to earlier functions or themselves. *)
open Typedtree
open Frontend

let only item =
  match item.str_desc with
  | Tstr_attribute ({attr_name={txt="vox.only";_};_} as a) ->
      begin match a.attr_payload with
      | PStr [{pstr_desc=Pstr_eval
            ({pexp_desc=Pexp_ident {txt=Lident name;_};pexp_attributes=[];_},[]);_}] ->
          Some (name,a)
      | _ -> fail a.attr_loc "expected [@@@vox.only name] for one top-level function"
      end
  | _ -> None

let name binding =
  match binding.vb_pat.pat_desc with
  | Tpat_var {id;_} -> Some id
  | Tpat_any -> None
  | Tpat_construct (_,d,_,[],None) when d.cstr_name = "()" -> None
  | _ -> fail binding.vb_loc "use a single name or () at the top level with [@@@vox.only]"

let references add e =
  let base = Tast_iterator.default_iterator in
  let expr self e =
    (match e.exp_desc with
    | Texp_ident {path=Pident id;_} -> add id
    | _ -> ());
    base.expr self e in
  let iter = {base with expr} in
  iter.expr iter e

let outside item label kind =
  let name = match label with Some id -> `String (Ident.name id) | None -> `Null in
  item.str_loc, `Assoc ["name",name; "kind",`String kind; "span",span item.str_loc]

(* The properties in front of [root] that are about functions that it needs, or about
   none of this module. A proof may need their help. *)
let about needed root items =
  let own = Hashtbl.create 16 in
  List.iter (fun item -> match item.str_desc with
    | Tstr_value (_,bindings) -> List.iter (fun b -> Option.iter (fun id -> Hashtbl.replace own id ()) (name b)) bindings
    | _ -> ()) items;
  let property b = List.exists (fun (a : Parsetree.attribute) -> a.attr_name.txt = "vox.check") b.vb_attributes in
  let rec go = function
    | {str_desc=Tstr_value (_,[b]); _} :: rest ->
        begin match name b with
        | Some id when Ident.same id root -> []
        | Some id when property b ->
            let used = ref [] in
            references (fun id -> if Hashtbl.mem own id then used := id :: !used) b.vb_expr;
            if !used = [] || List.exists (fun id -> Ident.Set.mem id needed) !used then id :: go rest else go rest
        | _ -> go rest
        end
    | _ :: rest -> go rest
    | [] -> [] in
  go items

let select ?(helped=false) ~request ~interface items =
  let declared = List.filter_map only items in
  if declared = [] && request = None then items,([],[]),[],(fun _ -> true) else
  let exports = List.filter_map (fun item ->
    match item.sig_desc with Tsig_value v -> Some v | _ -> None) interface in
  let requests = Hashtbl.create 16 in
  List.iter (fun v ->
    let key = v.val_name.txt in
    if Hashtbl.mem requests key then fail v.val_loc "duplicate declaration of %s" key;
    Hashtbl.add requests key v.val_attributes) exports;
  let names = Hashtbl.create 16 in
  List.iter (fun item ->
    match item.str_desc with
    | Tstr_value (_,bindings) ->
        List.iter (fun binding -> Option.iter (fun id ->
          let key = Ident.name id in
          if Hashtbl.mem names key then
            fail item.str_loc "ambiguous top-level name %s in a selected module" key;
          Hashtbl.add names key (id,binding.vb_loc)) (name binding)) bindings
    | _ -> ()) items;
  let needed = ref Ident.Set.empty in
  let add id = needed := Ident.Set.add id !needed in
  let find loc label =
    match Hashtbl.find_opt names label with
    | Some pair -> pair
    | None -> fail loc "no top-level binding named %s in this selection" label in
  let roots = match request with
    | None -> List.map (fun (label,(a : Parsetree.attribute)) -> label,a.attr_loc) declared
    | Some label ->
        let loc = match items with [] -> Location.none | item :: _ -> item.str_loc in
        [label,snd (find loc label)] in
  List.iter (fun (label,loc) ->
    let id,_ = find loc label in
    if Ident.Set.mem id !needed then fail loc "duplicate selection of %s" label;
    add id) roots;
  let include_binding id binding =
    references add binding.vb_expr;
    (* Contracts name ordinary earlier definitions. Their arguments
       are attributes, so the expression iterator cannot see them. *)
    let follow (a : Parsetree.attribute) =
      if Markers.vox a then match a.attr_payload with
      | PStr [{pstr_desc=Pstr_eval ({pexp_desc=Pexp_ident {txt=Lident id;_};_},[]);_}] ->
          add (fst (find a.attr_loc id))
      | _ -> () in
    List.iter follow binding.vb_attributes;
    Option.iter (List.iter follow) (Hashtbl.find_opt requests (Ident.name id)) in
  let rec read item (kept,inside,skipped) =
    match item.str_desc with
    | Tstr_attribute _ when Option.is_some (only item) -> kept,inside,skipped
    | Tstr_eval _ -> kept,inside,outside item None "initializer" :: skipped
    (* One of the functions that need each other brings the others. *)
    | Tstr_value (_,(_ :: _ :: _ as bindings)) when List.exists (fun b -> Option.fold ~none:false ~some:(fun id -> Ident.Set.mem id !needed) (name b)) bindings ->
        let ids = List.filter_map name bindings in
        List.iter add ids;
        List.iter2 include_binding ids bindings;
        item :: kept,List.map Ident.name ids @ inside,skipped
    | Tstr_value (_,(_ :: _ :: _ as bindings)) ->
        List.fold_right (fun b found -> read {item with str_desc=Tstr_value (Recursive,[b]); str_loc=b.vb_loc} found) bindings (kept,inside,skipped)
    | Tstr_value (_,[binding]) ->
        begin match name binding with
        | Some id when Ident.Set.mem id !needed ->
            include_binding id binding;
            item :: kept,Ident.name id :: inside,skipped
        | label ->
            (* A source-level selection must account for every request.
               An explicit editor query is a separate partial check. *)
            List.iter (fun a ->
              if Option.is_none request && Markers.vox a then
                fail a.attr_loc
                  "a Vox annotation is outside the selection. Include its function with [@@@vox.only name]")
              binding.vb_attributes;
            let kind = match binding.vb_expr.exp_desc with
              | Texp_function _ when Option.is_some label -> "function"
              | _ -> "initializer" in
            kept,inside,outside item label kind :: skipped
        end
    | _ -> item :: kept,inside,skipped in
  let kept,inside,skipped = List.fold_right read items ([],[],[]) in
  let kept,inside,skipped =
    match request with
    | Some label when helped ->
        List.iter add (about !needed (fst (Hashtbl.find names label)) items);
        List.fold_right read items ([],[],[])
    | _ -> kept,inside,skipped in
  let root (label,loc) = `Assoc ["name",`String label; "span",span loc] in
  let module Names = Set.Make (String) in
  let retained = Names.of_list inside in
  let keep label = Names.mem label retained in
  let export v =
    let name = v.val_name.txt in
    `Assoc ["name",`String name; "span",span v.val_loc; "included",`Bool (keep name)] in
  let public = if interface = [] then [] else ["exports",`List (List.map export exports)] in
  let mode = match request with None -> [] | Some label -> ["request",`String label] in
  let locations,skipped = List.split skipped in
  let omitted = if Option.is_some request then locations else [] in
  kept, (List.map snd declared,omitted),
  ["selection",`Assoc (["roots",`List (List.map root roots);
                        "included",`List (List.map (fun s -> `String s) inside);
                        "outside",`List skipped] @ public @ mode)],keep
