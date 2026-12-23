(* The native compiler has checked inclusion. Preserve its explicit
   signature too, so the proof boundary can be narrower than the body. *)
open Typedtree
open Frontend
module Data = Pure_types

let value providers families v =
  if v.val_prim <> [] then fail v.val_loc "expected a function, not an external";
  let scope = Data.scope ~providers families in
  let read t = Data.signature scope t.ctyp_loc t.ctyp_type in
  let rec arrows t =
    match t.ctyp_desc with
    | Ttyp_arrow (label,a,_,b,_) ->
        let arg = Data.parameter scope a.ctyp_loc a.ctyp_type in
        let arg = match label with Types.Optional _ -> Data.option arg | _ -> arg in
        let inputs,output,labels = arrows b in
        arg :: inputs,output,label :: labels
    | _ -> [],read t,[] in
  let inputs,output,labels = arrows v.val_desc in
  if inputs = [] then fail v.val_loc "expected a function signature";
  let requests = Markers.request ~interface:true v.val_attributes in
  `Assoc (["kind",`String "function"; "name",`String v.val_name.txt;
           "uid",`String (Format.asprintf "%a" Shape.Uid.print v.val_val.val_uid);
           "span",span v.val_loc; "arity",`Int (Data.arity scope);
           "inputs",`List inputs; "output",output] @ fst (Parallel_call.labels labels) @ requests)

(* Its implementation writes it out. No claim is about it alone. *)
let constant v =
  v.val_attributes = [] && v.val_prim = []
  && match Types.get_desc v.val_val.val_type with Tarrow _ | Tpoly _ -> false | _ -> true

let checked source signature =
  let items = Signatures.public signature in
  let attributes = List.concat_map (fun item -> match item.sig_desc with
    | Tsig_value v -> v.val_attributes
    | _ -> []) items in
  Markers.check ~interface:true source attributes;
  items

let inspect ~providers ~temporary ~keep items =
  let rec read families = function
    | [] -> []
    | item :: rest ->
        match item.sig_desc with
        | Tsig_type (_,ds) ->
            let families,codes = Data.declarations ~providers families ds in
            codes @ read families rest
        | Tsig_value v when not (keep v.val_name.txt) ->
            List.iter (fun a ->
              if not temporary && Markers.vox a then
                fail a.attr_loc "a Vox annotation on %s is outside the selection. Include it with [@@@vox.only %s]"
                  v.val_name.txt v.val_name.txt) v.val_attributes;
            read families rest
        | Tsig_open {open_expr=path,_;_} when Data.library providers path -> read families rest
        | Tsig_exception _ -> read families rest
        | Tsig_value v when constant v -> read families rest
        | Tsig_value v -> value providers families v :: read families rest
        | Tsig_module _ -> fail item.sig_loc "a signature can't show a submodule yet. Leave it out here, or move the module to a file of its own"
        | _ -> fail item.sig_loc "expected a type or one function per declaration" in
  `List (read Data.builtins items)
