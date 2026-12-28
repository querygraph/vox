(* Lower visits to a position and explicit reads. The buffer parameter
   supplies both the length and the indexed element. A fold also binds
   the preceding accumulator, with a seed evaluated before any visit. *)
open Typedtree
open Frontend
open Pure_expr

let searches = ["find_index"; "find_opt"; "exists"; "for_all"]

let element loc = function
  | `List [`String "data";`String "iarray";ty] -> ty
  | ty when ty = string_type -> char_type
  | _ -> fail loc "expected an immutable array"

let visit op read src i =
  let at = src.exp_loc in
  let array = read src in
  let input = match array with
    | `Assoc fields when List.assoc "op" fields = `String "var" ->
        element at (List.assoc "type" fields)
    | _ -> fail at "pass an immutable array or string parameter directly to %s" op in
  let length = int at "primitive" ["name",`String "Iarray.length"; "args",`List [array]] in
  let cell = node at input "primitive" ["name",`String "Iarray.get"; "args",`List [array;i]] in
  length,cell

(* What a loop uses at every position gets a name in front of it. The compiled call computes it first
   too: the last argument comes first. *)
let named ~reserve loc name value k =
  match value with
  | `Assoc fields when List.mem (List.assoc "op" fields) [`String "var"; `String "integer"] -> k value
  | _ ->
      local ~ty:(type_of value) reserve loc name (fun pat x ->
        let body = k x in
        node loc (type_of body) "let" ["pattern",pat; "value",value; "body",body])

let loop ~reserve ~apply ~read ~ty uid op loc args =
  let fold = op = "fold_left" and search = List.mem op searches in
  let result = if fold then ty else if search then bool_type else element loc ty in
  let index,length,callback,arguments,extra =
    local reserve loc "position" (fun index i ->
      match op,args with
      | "fold_left",[Types.Nolabel,Arg (f,_);Nolabel,Arg (seed,_);Nolabel,Arg (src,_)] ->
          let length,cell = visit op read src i in
          local ~ty reserve loc "accumulator" (fun accumulator x ->
            index,length,f,[x;cell],["accumulator",accumulator; "seed",read seed])
      | _,[Types.Nolabel,Arg (a,_);Nolabel,Arg (b,_)] when not fold ->
          if op = "init" then index,read a,b,[i],[] else
          let length,cell = visit op read b i in
          index,length,a,(if op = "map" || search then [cell] else [i;cell]),[]
      | _ -> fail loc "supply every argument to %s" op) in
  let body = apply callback result arguments in
  node loc ty (if fold then "fold" else if search then "search" else "tabulate")
    (["operation",`String ("Iarray." ^ op);
      "uid",`String (Format.asprintf "%a" Shape.Uid.print uid);
      "length",length; "index",index; "body",body] @ extra)

let rec capture ~reserve ~apply ~read ~ty uid op loc args =
  (* These have a character where the others have a function. *)
  let with_character op char args =
    named ~reserve loc "character" (read char) (fun c ->
      let apply _ _ = function [cell] when op <> "init" -> same_code loc cell c | _ -> c in
      capture ~reserve ~apply ~read ~ty uid op loc args) in
  match op,args with
  | "make",[_;_,Typedtree.Arg (char,_)] -> with_character "init" char args
  | "contains",[text;_,Arg (char,_) as last] -> with_character "exists" char [last;text]
  | "index_opt",[text;_,Arg (char,_) as last] -> with_character "find_index" char [last;text]
  | "init",_ -> loop ~reserve ~apply ~read ~ty uid op loc args
  | _ ->
      match List.rev args with
      | (_,Arg (src,_)) :: _ ->
          named ~reserve loc "array" (read src) (fun array ->
            let read e = if e == src then array else read e in
            loop ~reserve ~apply ~read ~ty uid op loc args)
      | _ -> fail loc "supply every argument to %s" op
