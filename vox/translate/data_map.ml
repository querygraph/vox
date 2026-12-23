(* A parallel worker that only applies a plain data function to each element. The function keeps
   its own translation, and the worker uses it without looking inside. *)
open Program

type t = {
  func : func;  (* The data function. *)
  types : ty list;
}

let rec payload = function
  | Param _ -> true
  | Data ("iarray", _) -> false
  | Data (_, args) -> List.for_all payload args
  | _ -> false

(* The function that a worker of this shape names. Anything else uses the machine model. *)
let candidate f =
  let array t = Fragment.array t && payload (Fragment.element t) in
  match traversal f with
  | Some { operation = Parallel _; body = { term = Call (name, [ _ ]); _ }; _ }
    when List.length f.params = 1 && (not f.recursive) && List.for_all array (f.output :: f.inputs) -> Some name
  | _ -> None

(* Account for every read and argument between the worker and [func]. *)
let resolve ~file worker (func : func) =
  let fail span = Issue.unsupported ~file span "%s" in
  match traversal worker, worker.params, worker.inputs with
  | Some { length; index; body = { term = Call (_, [ access ]); _ } as call; _ }, [ buffer ], [ input ] ->
    let same (arg : expr) p =
      match Resolved.slot p with Some slot -> arg.term = Var slot && arg.ty = p.pattern_type | None -> false in
    (match length.term with
     | Primitive { name = "Iarray.length"; args = [ xs ]; _ } when same xs buffer -> ()
     | _ -> fail length.span "use the length of the input to the parallel data function");
    (match access.term with
     | Primitive { name = "Iarray.get"; args = [ xs; i ]; _ } when same xs buffer && same i index && index.pattern_type = int -> ()
     | _ -> fail access.span "apply the data function to the current cell of the input");
    if rule Requires func <> None then fail call.span "apply a total wrapper that proves the data function's precondition";
    if worker.public && not func.public then fail call.span "export the operation named in the pointwise guarantee";
    let source = Fragment.element input and result = Fragment.element worker.output in
    let types =
      match Instance.arguments func [ source ] result with
      | Some types when access.ty = source && call.ty = result -> types
      | _ -> fail call.span "the cell operation must have the input and result element types" in
    if worker.check <> None && (func.check = None || result <> bool || func.gate <> None) then
      fail call.span "mark a total Boolean data property with [@@vox.check] before lifting it";
    { func; types }
  | _ -> invalid_arg "Data_map.resolve"

let apply name t = "(" ^ Spelling.instance name (List.map Spelling.ty t.types) ^ ")"
let term t = apply t.func.name t

let callback t array = Printf.sprintf "(Parallel.mapAt %s %s)" (term t) array
let predicate t array = Printf.sprintf "(Parallel.maps %s %s)" (term t) array

(* [holds] is a proof that the data function always returns true, if the worker promises that. *)
let proof t array ~holds =
  match holds with
  | None -> Printf.sprintf "(Parallel.map_ok %s %s)" (term t) array
  | Some holds -> Printf.sprintf "(Parallel.every %s %s %s)" (term t) array holds
