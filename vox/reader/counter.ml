(* A fresh, nonescaping integer reference is the entire private state.
   Each branch either leaves it alone or assigns exactly once at its
   end. Pure reads of !cell refer to its value on entry to this visit. *)
open Typedtree
open Frontend
open Pure_expr

let deref = path ["!"]

let read_cell loc cell arg =
  match cell with
  | Some (id,slot) when matches id arg -> int loc "var" ["slot",`Int slot]
  | _ -> fail loc "read only the private counter"

let allocation = Loop.allocation (path ["ref"])

let capture ~reserve ~annotations ~read ~scope e (cell,uid,create,args,rest) =
  let initial = match args with
    | [x] when Pure_types.integer x.exp_type -> x
    | _ -> fail create.exp_loc "use a fresh int ref for the running value" in
  let seed = read initial in
  let loop,result,i,limit,body = Loop.parts annotations e create rest in
  (match call deref result with
   | [arg] when matches cell arg -> ()
   | _ -> fail result.exp_loc "return the final value of the private counter");
  let length = read limit in
  let index = reserve () in
  let accumulator = reserve () in
  let read,pattern = scope i index (Some (cell,accumulator)) in
  let old = int create.exp_loc "var" ["slot",`Int accumulator] in
  let write e =
    let loc = e.exp_loc in
    let store dest rhs =
      if not (matches cell dest) then fail dest.exp_loc "write only the private counter";
      rhs in
    let change dest op =
      store dest (int loc "primitive" ["name",`String op;
          "args",`List [old; int loc "integer" ["value",`Int 1]]]) in
    match call (path [":="]) e,call (path ["incr"]) e,call (path ["decr"]) e with
    | [dest;rhs],_,_ -> store dest (read rhs)
    | _,[dest],_ -> change dest "+"
    | _,_,[dest] -> change dest "-"
    | _ -> fail loc "end each branch with one assignment, incr, decr or ()" in
  let step,writes = Loop.visit ~annotations ~pattern ~read ~ty:integer_type
      ~skip:(fun _ -> old) ~write body in
  int e.exp_loc "fold"
    ["operation",`String "for"; "uid",`String uid;
     "length",length; "index",Loop.bind loop i index;
     "accumulator",Loop.bind loop cell accumulator;
     "seed",seed; "body",step; "cell",Loop.locations create loop writes result]
