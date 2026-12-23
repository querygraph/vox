(* Types that one declaration joins with [and], each after those that it mentions. *)
open Typedtree

let mentioned d =
  let found = ref [] in
  let typ (self : Tast_iterator.iterator) t =
    (match t.ctyp_desc with Ttyp_constr (Pident id,_,_) -> found := id :: !found | _ -> ());
    Tast_iterator.default_iterator.typ self t in
  let iterator = {Tast_iterator.default_iterator with typ} in
  iterator.type_declaration iterator d;
  !found

let rec sort = function
  | [] -> []
  | ds ->
      let ready d =
        let others = List.filter (fun o -> o != d) ds in
        not (List.exists (fun o -> List.exists (Ident.same o.typ_id) (mentioned d)) others) in
      match List.partition ready ds with
      | [],d :: _ ->
          Frontend.fail d.typ_loc "%s and another type need each other. Vox can check a type that needs only itself" d.typ_name.txt
      | ready,rest -> ready @ sort rest
