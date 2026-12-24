(* The program as its author wrote it, for one whose nested types got names of their own, and
   whose records got constructors.

   The proofs are about the program with the new names. Everything that a reader sees, and what
   the compiler runs, has the types of the author. *)
open Program

type t = {
  layouts : Layouts.t;
  functions : (string * Resolved.definition) list;  (* Only [func] has the types of the author. *)
  value : Native.value -> Native.value;  (* From a value of the other program. *)
  renamed : bool;
}

let same ~layouts functions = { layouts; functions; value = Fun.id; renamed = false }

let make ~file ~layouts declarations functions =
  let nested = List.concat_map (fun (m : Nested.made) -> List.map (fun (tag, name) -> name, (m.whole, tag)) m.tags) (Nested.made ~file (Names.distinct declarations)) in
  let reserved = List.map (fun (tag, (d, own)) -> tag, (Layouts.general d, own)) (Names.changed declarations) in
  let records =
    let changed d = match Layouts.find layouts (Layouts.general d) with Some (other, _) -> d.record <> None && other.record = None | None -> false in
    List.map (fun d -> let tag = (List.hd d.variants).variant in tag, (Layouts.general d, tag)) (List.filter changed (data_types declarations)) in
  match nested @ records @ reserved with
  | [] -> same ~layouts functions
  | names ->
    let layouts = List.map (fun d -> [ d ]) (data_types declarations) and own = Program.functions declarations in
    let rec value : Native.value -> Native.value = function
      | Constructor (tag, parts) ->
        let parts = List.map value parts in
        (match List.assoc_opt tag names with Some (ty, tag) -> Native.build layouts ty tag parts | None -> Constructor (tag, parts))
      | Together parts -> Together (List.map value parts)
      | Record fields -> Record (List.map (fun (label, v) -> label, value v) fields)
      | Optional v -> Optional (Option.map value v)
      | Array a -> Array { a with default = value a.default; cells = List.map (fun (i, v) -> i, value v) a.cells }
      | Function f -> Function { f with usual = value f.usual; except = Option.map (fun (e : Native.except) -> { e with special = value e.special; other = value e.other }) f.except }
      | (Integer _ | Boolean _ | Character _) as v -> v in
    let definition (name, (d : Resolved.definition)) =
      let func = List.find (fun (f : func) -> f.name = name) own in
      name, { d with func = { (fst (Resolve.direct func)) with recursive = d.func.recursive } } in
    { layouts; functions = List.map definition functions; value; renamed = true }

let func t (f : func) = (List.assoc f.name t.functions).Resolved.func

(* What goes wrong at the same place in the author's program, with the inputs that it has there. *)
let fault t ~libraries ?position target (f : func) inputs (report : Native.report) =
  if not t.renamed then Some (inputs, report)
  else
    let inputs = List.map t.value inputs in
    let faults = Option.value (Native.faults ~libraries ~layouts:t.layouts ?position target t.functions (func t f) inputs) ~default:[] in
    Option.map (fun report -> inputs, report) (List.find_opt (fun (r : Native.report) -> r.at.span = report.at.span) faults)
