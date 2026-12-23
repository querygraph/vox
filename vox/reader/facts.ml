(* What is known at some place about variables that keep their values: the tests around it, the
   range of an index and simple definitions. A function that is taken out of there is told the
   facts about what it uses, and Vox proves them at each call. So a fact only has to be useful here,
   and not to be right. *)
open Typedtree
open Frontend
open Pure_context

let add ctx facts = ctx.facts <- facts @ ctx.facts

type side = Constant of int | Variable of Ident.t | Length of Ident.t * Types.type_expr

(* An integer that is easy to compute: something plus a small constant. *)
type value = side * int

(* The integer [id] compared with a value. Where that would go past the limits of an integer, this
   is true and says nothing. *)
let compared loc id (op,(side,more : value)) =
  let int op fields = Pure_expr.int loc op fields in
  let number n = int "integer" ["value",`Int n] in
  let op,more = match op,more with "<=",-1 -> "<",0 | ">=",1 -> ">",0 | _ -> op,more in
  let truth op fields = node loc Pure_expr.bool_type "primitive" (["name",`String op] @ fields) in
  let test op a b = truth op ["family",`String "int"; "args",`List [a;b]] in
  let name,about,read = match side with
    | Constant n -> string_of_int n,[],(fun _ -> number n)
    | Variable other -> Ident.unique_name other,[other,Predef.type_int],(fun var -> var other)
    | Length (list,ty) ->
        "length " ^ Ident.unique_name list,[list,ty],(fun var -> int "primitive" ["name",`String "Iarray.length"; "args",`List [var list]]) in
  let holds _ var =
    let base = read var in
    if more = 0 then test op (var id) base
    else
      let value = int "primitive" ["name",`String "+"; "args",`List [base;number more]] in
      let past = if more < 0 then test "<" base (number (min_int - more)) else test ">" base (number (max_int - more)) in
      truth "||" ["args",`List [past;test op (var id) value]] in
  {key=Printf.sprintf "%s %s %s + %d" (Ident.unique_name id) op name more; about=(id,Predef.type_int) :: about; at=None; holds}

let variable_of ctx e = match e.exp_desc with
  | Texp_ident {path=Pident id as p;_} when variable ctx e.exp_type p <> None -> Some id
  | _ -> None

let rec value ctx e : value option =
  match e.exp_desc with
  | Texp_constant (Const_int n) -> Some (Constant n,0)
  | Texp_ident _ -> Option.map (fun id -> Variable id,0) (variable_of ctx e)
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};_},[_,Arg (x,_)],_,_,_,_) when Path.same p (path ["Iarray";"length"]) || Path.same p (path ["String";"length"]) ->
      Option.map (fun id -> Length (id,x.exp_type),0) (variable_of ctx x)
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};_},[_,Arg (x,_);_,Arg ({exp_desc=Texp_constant (Const_int n);_},_)],_,_,_,_) when 0 < n && n < 1 lsl 30 ->
      let more = if Path.same p (path ["-"]) then Some (-n) else if Path.same p (path ["+"]) then Some n else None in
      (match more,value ctx x with
       | Some more,Some ((Variable _ | Length _ as side),0) -> Some (side,more)
       | _ -> None)
  | _ -> None

(* [id] is the value of [e]. *)
let defined ctx id e =
  if Data.integer e.exp_type then Option.to_list (Option.map (fun value -> compared e.exp_loc id ("=",value)) (value ctx e)) else []

(* The variables of a value that is as easy to compute as to keep. *)
let rec simple ctx e =
  match e.exp_desc with
  | Texp_constant (Const_int _ | Const_char _) -> Some []
  | Texp_ident _ -> Option.map (fun id -> [id,e.exp_type]) (variable_of ctx e)
  | Texp_field {record;label={lbl_mut=Immutable;_};_} -> simple ctx record
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};_},[_,Arg (x,_)],_,_,_,_)
    when Path.same p (path ["Iarray";"length"]) || Path.same p (path ["String";"length"]) -> simple ctx x
  | _ -> None

(* What a [test] says if its answer is [yes]. [read] reads an expression. *)
let rec tested ~read ctx test yes =
  match test.exp_desc with
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};_},[_,Arg (x,_)],_,_,_,_) when Path.same p (path ["not"]) -> tested ~read ctx x (not yes)
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};_},[_,Arg (a,_);_,Arg (b,_)],_,_,_,_) ->
      let is name = Path.same p (path [name]) in
      if is (if yes then "&&" else "||") then tested ~read ctx a yes @ tested ~read ctx b yes
      else if Data.ordered a.exp_type && List.exists is ["=";"<>";"<";"<=";">";">="] then
        match simple ctx a,simple ctx b with
        | Some left,Some right when left @ right <> [] ->
            let {Location.loc_start=first;loc_end=last;_} = test.exp_loc in
            let holds ctx _ =
              let answer = read ctx test in
              if yes then answer else node test.exp_loc Pure_expr.bool_type "primitive" ["name",`String "not"; "args",`List [answer]] in
            [{key=Printf.sprintf "%b at %d-%d" yes first.pos_cnum last.pos_cnum; about=left @ right; at=None; holds}]
        | _ -> []
      else []
  | _ -> []
