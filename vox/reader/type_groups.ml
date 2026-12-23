(* Types that one declaration joins with [and], each after those that it mentions. Those that need
   each other stay together. *)
open Typedtree

let mentions run x =
  let found = ref [] in
  let typ (self : Tast_iterator.iterator) t =
    (match t.ctyp_desc with Ttyp_constr (Pident id,_,_) -> found := id :: !found | _ -> ());
    Tast_iterator.default_iterator.typ self t in
  let iterator = {Tast_iterator.default_iterator with typ} in
  run iterator x;
  !found

let mentioned = mentions (fun i d -> i.Tast_iterator.type_declaration i d)
let inside = mentions (fun i t -> i.Tast_iterator.typ i t)

(* All that [d] needs, directly or through others. *)
let rec needs ?(seen=[]) all d =
  let next seen o =
    if List.memq o seen || not (List.exists (Ident.same o.typ_id) (mentioned d)) then seen
    else needs ~seen:(o :: seen) all o in
  List.fold_left next seen all

let rec sort = function
  | [] -> []
  | ds ->
      let group d = List.filter (fun o -> o == d || (List.memq o (needs ds d) && List.memq d (needs ds o))) ds in
      let ready d = List.for_all (fun o -> List.memq o (group d)) (needs ds d) in
      let first = group (List.find ready ds) in
      first :: sort (List.filter (fun d -> not (List.memq d first)) ds)

(* The types with values of their own type in a list or another type, or that need each other. *)
let linked structure =
  let within d =
    let fields = match d.typ_kind with
      | Ttype_variant cs -> List.concat_map (fun c -> match c.cd_args with Cstr_tuple args -> List.map (fun a -> a.ca_type) args | _ -> []) cs
      | Ttype_record ls -> List.map (fun l -> l.ld_type) ls
      | _ -> [] in
    let itself t = match t.ctyp_desc with
      | Ttyp_constr (Pident id,_,_) | Ttyp_poly ([],{ctyp_desc=Ttyp_constr (Pident id,_,_);_}) -> Ident.same id d.typ_id
      | _ -> false in
    List.exists (fun t -> not (itself t) && List.exists (Ident.same d.typ_id) (inside t)) fields in
  let group = function [d] when not (within d) -> [] | ds -> List.map (fun d -> d.typ_id) ds in
  List.concat_map (fun item -> match item.str_desc with
    | Tstr_type (_,ds) -> List.concat_map group (sort ds)
    | _ -> []) structure
