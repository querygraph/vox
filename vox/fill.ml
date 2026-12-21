(* A scratch array cannot occur in a pure expression. Its only legal
   uses are the exact destination of a store to i and the final copy. *)
open Typedtree
open Frontend
open Pure_expr

let allocation = Loop.allocation (path ["Array";"make"])

let input e =
  match call (path ["Iarray";"length"]) e with
  | [{exp_desc=Texp_ident {path=Pident id;_};_}] -> id
  | _ -> fail e.exp_loc "use the length of an immutable array parameter"

let capture ~reserve ~annotations ~read ~scope ~output e (out,uid,create,args,rest) =
  let size,filler = match args with
    | [size;filler] -> size,filler
    | _ -> fail create.exp_loc "supply a length and an initial value to Array.make" in
  let ty = Traversal.element e.exp_loc output in
  if ty <> integer_type && ty <> bool_type then
    fail e.exp_loc "fill an array of integers or Booleans";
  (match filler.exp_desc with
   | Texp_constant (Const_int _) | Texp_construct (_,_,_,[],_) | Texp_ident _ -> ()
   | _ -> fail filler.exp_loc "initialize the private array with a literal or an argument");
  let initial = read filler in
  let length = read size in
  let loop,result,i,limit,body = Loop.parts annotations e create rest in
  annotations limit.exp_extra;
  if not (Ident.same (input size) (input limit)) then
    fail limit.exp_loc "iterate over the same input that sets the length of the output";
  (match call (path ["Iarray";"of_array"]) result with
   | [arg] when matches out arg -> ()
   | _ -> fail result.exp_loc "return Iarray.of_array of the private array after the loop");
  let index = reserve () in
  let read,pattern = scope i index None in
  let skip loc = fail loc "write the current slot on every branch of the loop" in
  let write e =
    match call (path ["Array";"set"]) e with
    | [dest;position;rhs] ->
        if not (matches out dest) then fail dest.exp_loc "write only the private output array";
        if not (matches i position) then fail position.exp_loc "use the loop index as the destination";
        read rhs
    | _ -> fail e.exp_loc "end each branch with one write to the current slot" in
  let value,writes = Loop.visit ~annotations ~pattern ~read ~ty ~skip ~write body in
  node e.exp_loc output "tabulate"
    ["operation",`String "Array.set"; "uid",`String uid;
     "length",length; "index",Loop.bind loop i index; "body",value;
     "initial",initial; "storage",Loop.locations create loop writes result]
