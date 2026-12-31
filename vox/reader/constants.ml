(* A top-level value such as [let limit = 100] is written out wherever it is used, before
   anything else is read. It is the same value, because the module evaluates it once and nothing
   in it can change. A client can use the numbers and the text of a library in the same way. *)
open Typedtree
open Frontend

(* The result of an operation on two numbers, unless it leaves the range of a machine integer. *)
let sum a b = let c = a + b in if (a < 0) = (b < 0) && (c < 0) <> (a < 0) then None else Some c
let difference a b = let c = a - b in if (a < 0) <> (b < 0) && (c < 0) <> (a < 0) then None else Some c
let product a b =
  let c = a * b in
  if a = 0 || (c / a = b && not (a = -1 && b = min_int)) then Some c else None

let arithmetic =
  [path ["+"],sum; path ["-"],difference; path ["*"],product; path ["~-"],(fun a _ -> difference 0 a)]
let limits = List.concat_map (fun name -> [path [name]; path ["Int";name]]) ["min_int"; "max_int"]

(* No call, and no division, which can fail before the module is ready. *)
let rec plain e =
  match e.exp_desc with
  | Texp_constant (Const_int _ | Const_char _ | Const_string _) -> true
  | Texp_ident {path;_} -> List.exists (Path.same path) limits
  | Texp_construct (_,_,_,args,_) -> List.for_all (fun (_,e) -> plain e) args
  | Texp_tuple (parts,_) -> List.for_all (fun (_,e) -> plain e) parts
  | Texp_record {fields;extended_expression=None;_} ->
      Array.for_all (function _,_,Overridden (_,e) -> plain e | _ -> false) fields
  | Texp_apply ({exp_desc=Texp_ident {path;_};_},args,_,_,_,_) ->
      e.exp_attributes = [] && List.exists (fun (p,_) -> Path.same path p) arithmetic
      && List.for_all (function Types.Nolabel,Arg (e,_) -> plain e | _ -> false) args
  | _ -> false

(* The use keeps its own place and type, so that a report points at it. *)
let written use value =
  let base = Tast_mapper.default in
  let expr self e = base.expr self {e with exp_loc=use.exp_loc} in
  let copy = expr {base with expr} value in
  {copy with exp_type=use.exp_type; exp_extra=value.exp_extra @ use.exp_extra}

(* [60 * 60] is one number for the rest of Vox. Where a sum is too large it stays, and is refused. *)
let rec fold e =
  let base = Tast_mapper.default in
  let e = base.expr {base with expr=(fun _ e -> fold e)} e in
  match e.exp_desc with
  | Texp_apply ({exp_desc=Texp_ident {path;_};_},args,_,_,_,_) ->
      let number = function _,Arg ({exp_desc=Texp_constant (Const_int n);_},_) -> Some n | _ -> None in
      let result = match List.find_opt (fun (p,_) -> Path.same path p) arithmetic,List.map number args with
        | Some (_,f),[Some a;Some b] -> f a b
        | Some (_,f),[Some a] -> f a 0
        | _ -> None in
      Option.fold ~none:e ~some:(fun n -> {e with exp_desc=Texp_constant (Const_int n)}) result
  | _ -> e

(* The parts of a library's own types have other names outside it, so its records stay there. *)
let rec portable e =
  match e.exp_desc with
  | Texp_construct (_,d,_,args,_) ->
      List.exists (Path.same (Data_types.cstr_res_type_path d)) Predef.[path_bool; path_option]
      && List.for_all (fun (_,e) -> portable e) args
  | Texp_tuple (parts,_) -> List.for_all (fun (_,e) -> portable e) parts
  | Texp_record _ -> false
  | _ -> true

let binding item =
  match item.str_desc with
  | Tstr_value (Nonrecursive,[{vb_pat={pat_desc=Tpat_var {id;_};_};vb_expr=value;vb_attributes=[];_}])
    when plain value -> Some (id,fold value)
  | _ -> None

(* [let none = [] in e] gives a value of every type, and each use has a type of its own. *)
let of_any_type value =
  let found = ref false in
  let rec look ty =
    match Types.get_desc ty with Tvar _ -> found := true | _ -> Btype.iter_type_expr look ignore ty in
  look value.exp_type;
  !found

let rec replace known : Tast_mapper.mapper =
  let base = Tast_mapper.default in
  let expr self e =
    match e.exp_desc with
    | Texp_let (Nonrecursive,[{vb_pat={pat_desc=(Tpat_var _ | Tpat_any) as pattern;_};vb_expr=value;vb_attributes=[];_}],body)
      when of_any_type value && plain (self.Tast_mapper.expr self value) ->
        let known = match pattern with
          | Tpat_var {id;_} -> (Path.Pident id,self.expr self value) :: known
          | _ -> known in
        let mapper : Tast_mapper.mapper = replace known in
        let body = mapper.expr mapper body in
        {body with exp_extra=body.exp_extra @ e.exp_extra}
    | Texp_ident {path;_} ->
        (match List.find_opt (fun (other,_) -> Path.same path other) known with
        | Some (_,value) -> written e value
        | None -> e)
    | _ -> base.expr self e in
  {base with expr}

let write_out libraries items =
  let next (known,items) item =
    let mapper = replace known in
    let item = mapper.structure_item mapper item in
    match binding item with
    | Some (id,value) -> (Path.Pident id,value) :: known,items
    | None -> known,item :: items in
  let known,items = List.fold_left next (libraries,[]) items in
  known,List.rev items

(* What a library's interface exports of them. The library exports the last value that it binds
   to a name, and that one may be no constant. So a constant counts only if it is among
   [offered], the bindings that are the last of their names. *)
let library unit_name ~exported ~offered items =
  let unit = Path.Pident (Ident.create_persistent unit_name) in
  let known,_ = write_out [] items in
  List.filter_map (fun (path,value) ->
    let name = Path.last path in
    if List.mem name exported && List.exists (Path.same path) offered && portable value then Some (Path.Pdot (unit,name),value)
    else None) known
