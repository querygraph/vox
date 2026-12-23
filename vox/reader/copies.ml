(* Copies of functions, to put one inside another. *)
open Typedtree
open Frontend

let name b = match b.vb_pat.pat_desc with
  | Tpat_var {id;_} -> id
  | _ -> fail b.vb_loc "expected a function with a name"

let mentions id e =
  let found = ref false in
  let base = Tast_iterator.default_iterator in
  let expr self e = if matches id e then found := true else base.expr self e in
  let i = {base with expr} in
  i.expr i e;
  !found

(* A copy of [e] has variables of its own, because the reader knows a function inside it by its
   place in the tree. [names] has other variables to replace. *)
let copy names e =
  let names = ref names in
  let own id = match List.find_opt (fun (other,_) -> Ident.same id other) !names with
    | Some (_,fresh) -> fresh
    | None -> id in
  let base = Tast_iterator.default_iterator in
  let known id = List.exists (fun (other,_) -> Ident.same id other) !names in
  let bind id = if not (known id) then names := (id,Frontend.variable (Ident.name id)) :: !names in
  let pat : type k. Tast_iterator.iterator -> k general_pattern -> unit = fun self p ->
    (match p.pat_desc with Tpat_var {id;_} | Tpat_alias {id;_} -> bind id | _ -> ());
    base.pat self p in
  let expr self e =
    (match e.exp_desc with Texp_for {for_id;_} -> bind for_id | _ -> ());
    base.expr self e in
  let i = {base with pat; expr} in
  i.expr i e;
  let base = Tast_mapper.default in
  let pat : type k. Tast_mapper.mapper -> k general_pattern -> k general_pattern = fun self p ->
    let p = base.pat self p in
    match p.pat_desc with
    | Tpat_var v -> {p with pat_desc=Tpat_var {v with id=own v.id}}
    | Tpat_alias v -> {p with pat_desc=Tpat_alias {v with id=own v.id}}
    | _ -> p in
  let expr self e =
    let e = base.expr self e in
    match e.exp_desc with
    | Texp_ident ({path=Pident id;_} as i) -> {e with exp_desc=Texp_ident {i with path=Pident (own id)}}
    | Texp_for f -> {e with exp_desc=Texp_for {f with for_id=own f.for_id}}
    | _ -> e in
  let m = {base with pat; expr} in
  m.expr m e

(* What the copy inside another function has to keep. A rule about the answer is proved for the
   function itself, and nothing in the group relies on it. But a rule about the arguments also
   binds the calls in the group, so the reader checks it there. It can also be in the signature. *)
let rules interface b =
  let declared item = match item.sig_desc with
    | Tsig_value v when Ident.name v.val_id = Ident.name (name b) -> v.val_attributes
    | _ -> [] in
  let kept (a : Parsetree.attribute) = match a.attr_name.txt with
    | "vox.requires" -> true
    | "vox.ensures" | "vox.check" | "vox.law" -> false
    | other when Markers.vox a -> fail a.attr_loc "Vox can't check [@@@@%s] on a function that needs %s" other "another one, which needs it"
    | _ -> false in
  List.filter kept (b.vb_attributes @ List.concat_map declared interface)
