(* Lower visits to a position and explicit reads. The buffer parameter
   supplies both the length and the indexed element. A fold also binds
   the preceding accumulator, with a seed evaluated before any visit. *)
open Typedtree
open Frontend
open Pure_expr

let searches = ["find_index"; "find_opt"; "exists"; "for_all"]

let element loc = function
  | `List [`String "data";`String "iarray";ty] -> ty
  | _ -> fail loc "expected an immutable array"

let visit op read src i =
  let at = src.exp_loc in
  let array = read src in
  let input = match array with
    | `Assoc fields when List.assoc "op" fields = `String "var" ->
        element at (List.assoc "type" fields)
    | _ -> fail at "pass an immutable array parameter directly to Iarray.%s" op in
  let length = int at "primitive" ["name",`String "Iarray.length"; "args",`List [array]] in
  let cell = node at input "primitive" ["name",`String "Iarray.get"; "args",`List [array;i]] in
  length,cell

let capture ~reserve ~annotations ~parameter ~callee ~read ~ty uid op loc args =
  let fold = op = "fold_left" and search = List.mem op searches in
  if fold && ty <> integer_type then fail loc "use an int accumulator in Iarray.fold_left";
  let result = if fold then ty else if search then bool_type else element loc ty in
  let index,length,callback,arguments,extra =
    local reserve loc "position" (fun index i ->
      match op,args with
      | "fold_left",[Types.Nolabel,Arg (f,_);Nolabel,Arg (seed,_);Nolabel,Arg (src,_)] ->
          let length,cell = visit op read src i in
          local reserve loc "accumulator" (fun accumulator x ->
            index,length,f,[x;cell],["accumulator",accumulator; "seed",read seed])
      | _,[Types.Nolabel,Arg (a,_);Nolabel,Arg (b,_)] when not fold ->
          if op = "init" then index,read a,b,[i],[] else
          let length,cell = visit op read b i in
          index,length,a,(if op = "map" || search then [cell] else [i;cell]),[]
      | _ -> fail loc "supply every argument to Iarray.%s" op) in
  annotations callback.exp_extra;
  let at = callback.exp_loc in
  let body = match callback.exp_desc with
    | Texp_function {params;body=Tfunction_body body;_}
      when List.length params = List.length arguments ->
        let patterns = List.map parameter params in
        List.fold_right2 (fun pat value body ->
          node at result "let" ["pattern",pat; "value",value; "body",body])
          patterns arguments (read body)
    | Texp_ident {path;desc;_} ->
        let kind,name,extra = callee at path desc.val_uid (List.length arguments) in
        (match kind with
         | "call" | "import" -> node at result kind
             (["name",`String name; "args",`List arguments] @ extra)
         | "integer_call" -> integer reserve at name arguments
         | "primitive" when fold && (name = "+" || name = "-") ->
             int at "primitive" ["name",`String name; "args",`List arguments]
         | _ -> fail at "put the operation inside the Iarray.%s callback" op)
    | _ -> fail at "use a named function or a complete Iarray.%s callback" op in
  node loc ty (if fold then "fold" else if search then "search" else "tabulate")
    (["operation",`String ("Iarray." ^ op);
      "uid",`String (Format.asprintf "%a" Shape.Uid.print uid);
      "length",length; "index",index; "body",body] @ extra)
