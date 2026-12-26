(* The order that a list is sorted by. [compare] on integers has one answer for a sorted list, so any
   way to sort gives the same list, and Vox may read the simplest one. The comparison can also be about
   a key, as in [fun a b -> compare a.price b.price]. Then two elements can be equal without being the
   same, and only [List.stable_sort] says which one comes first.

   Any other function could be no order at all, and then the answer depends on how the library sorts. *)
open Typedtree

type side = First | Second

type t =
  | Whole of side  (* The elements. [Second] is on the left in [fun a b -> compare b a]. *)
  | Key of { params : function_param list; left : expression; right : expression }

let comparisons = List.map Frontend.path [["compare"]; ["Int";"compare"]; ["Char";"compare"]]
let compares path = List.exists (Path.same path) comparisons

(* Is it the same part of [x] on the left as of [y] on the right? *)
let rec same_key x y left right =
  match left.exp_desc,right.exp_desc with
  | Texp_ident {path=Pident a;_},Texp_ident {path=Pident b;_} -> Ident.same a x && Ident.same b y
  | Texp_field {record=a;label=la;_},Texp_field {record=b;label=lb;_} ->
      la.lbl_pos = lb.lbl_pos && la.lbl_name = lb.lbl_name && same_key x y a b
  | Texp_apply ({exp_desc=Texp_ident {path=f;_};_},[Nolabel,Arg (a,_)],_,_,_,_),
    Texp_apply ({exp_desc=Texp_ident {path=g;_};_},[Nolabel,Arg (b,_)],_,_,_,_) -> Path.same f g && same_key x y a b
  | _ -> false

let variable e = match e.exp_desc with Texp_ident {path=Pident _;_} -> true | _ -> false

let read f =
  match f.exp_desc with
  | Texp_ident {path;_} when compares path -> Some (Whole First)
  | Texp_function {params=[{fp_kind=Tparam_pat {pat_desc=Tpat_var {id=a;_};_};_};{fp_kind=Tparam_pat {pat_desc=Tpat_var {id=b;_};_};_}] as params;
                   body=Tfunction_body {exp_desc=Texp_apply ({exp_desc=Texp_ident {path;_};_},[Nolabel,Arg (left,_);Nolabel,Arg (right,_)],_,_,_,_);_};_}
    when compares path ->
      let up = same_key a b left right in
      if not (up || same_key b a left right) then None
      else if variable left then Some (Whole (if up then First else Second))
      else Some (Key {params;left;right})
  | _ -> None
