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

(* The scheduler supplies a half-open range. The two local bounds
   are available only here. They cannot escape or influence the value
   computed at an index, so the worker is independent of the grain. *)
let slice annotations callback =
  let lower,upper,loop = match callback.exp_desc with
    | Texp_function {
        params=[{fp_arg_label=Nolabel;fp_kind=Tparam_pat lo;fp_partial=Total;_};
                {fp_arg_label=Nolabel;fp_kind=Tparam_pat hi;fp_partial=Total;_}];
        body=Tfunction_body loop;_} -> binder lo,binder hi,loop
    | _ -> fail callback.exp_loc "use fun lo hi -> for i = lo to hi - 1 do ... done" in
  annotations loop.exp_extra;
  match loop.exp_desc with
  | Texp_for {for_id;for_dir=Upto;for_from;for_to;for_body;_} ->
      annotations for_from.exp_extra;
      annotations for_to.exp_extra;
      if not (matches lower for_from) then
        fail for_from.exp_loc "start at the lower bound supplied to this worker";
      (match call (path ["-"]) for_to with
       | [hi;one] when matches upper hi && Frontend.integer 1 one ->
           annotations hi.exp_extra;
           annotations one.exp_extra
       | _ ->
           fail for_to.exp_loc
             "stop at the upper bound minus one. The upper bound belongs to the next range or is past the end");
      loop,for_id,for_body
  | _ -> fail loop.exp_loc "each worker must run one forward loop over its whole range"

let parts annotations read e create rest =
  match rest.exp_desc with
  | Texp_let (Nonrecursive,[{vb_pat={pat_desc=Tpat_any;pat_extra=[];_};vb_expr=run;_}],result) ->
      List.iter (fun x -> annotations x.exp_extra) [e;create;rest;run;result];
      (match run.exp_desc with
       | Texp_apply ({exp_desc=Texp_ident {path=p;desc;_};exp_extra;_},args,_,_,_,None)
         when Path.same p Parallel_call.scheduler ->
           annotations exp_extra;
           let fields,size,callback =
             Parallel_call.arguments ~annotations ~read "Aurox.Scheduler.map" run args in
           let loop,i,body = slice annotations callback in
           let site = `Assoc ["uid",`String (Format.asprintf "%a" Shape.Uid.print desc.val_uid);
                              "span",span run.exp_loc] in
           loop,result,i,size,body,("ranges",site)::fields
       | _ -> fail run.exp_loc "use Aurox.Scheduler.map to partition the output")
  | _ ->
      let loop,result,i,limit,body = Loop.parts annotations e create rest in
      loop,result,i,limit,body,[]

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
  let loop,result,i,limit,body,dispatch = parts annotations read e create rest in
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
    (dispatch @ ["operation",`String "Array.set"; "uid",`String uid;
     "length",length; "index",Loop.bind loop i index; "body",value;
     "initial",initial; "storage",Loop.locations create loop writes result])
