(* The type checker has identified the standard function. Reduce visits
   to a position and explicit reads. A map source is a single immutable
   parameter, so using it for both the length and a read is safe. *)
open Typedtree
open Frontend
open Pure_expr

let element loc = function
  | `List [`String "data";`String "iarray";ty] -> ty
  | _ -> fail loc "expected an immutable array"

let capture ~reserve ~annotations ~parameter ~callee ~read ~ty uid op loc args =
  let first,second = match args with
    | [Types.Nolabel,Arg (a,_);Types.Nolabel,Arg (b,_)] -> a,b
    | _ -> fail loc "expected both arguments to Iarray.%s" op in
  let result = element loc ty in
  let index,length,callback,arguments =
    local reserve loc "position" (fun index i ->
      if op = "init" then index,read first,second,[i] else begin
        let at = second.exp_loc in
        let array = read second in
        let input = match array with
          | `Assoc fields when List.assoc "op" fields = `String "var" ->
              element at (List.assoc "type" fields)
          | _ -> fail at "pass an immutable array parameter directly to Iarray.%s" op in
        let size = int at "primitive" ["name",`String "Iarray.length"; "args",`List [array]] in
        let cell = node at input "primitive" ["name",`String "Iarray.get"; "args",`List [array;i]] in
        index,size,first,(if op = "map" then [cell] else [i;cell])
      end) in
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
         | _ -> fail at "put the operation inside the Iarray.%s callback" op)
    | _ -> fail at "use a named function or a complete Iarray.%s callback" op in
  node loc ty "tabulate"
    ["operation",`String ("Iarray." ^ op);
     "uid",`String (Format.asprintf "%a" Shape.Uid.print uid);
     "length",length; "index",index; "body",body]
