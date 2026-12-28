(* Say why a proof failed: with an example that breaks the program, or with what is missing. *)
open Program

type phase = Start | Induction | Return  (* The three parts of a proof about a fold. *)

(* Look for a wrong fold on arrays with up to this many elements. *)
let longest_fold = 2

let rec show (target : Target.t) : Native.value -> string = function
  | Boolean b -> string_of_bool b
  | Character c -> Printf.sprintf "%C" c
  | Constructor (("[]" | "::"), _) as list -> Printf.sprintf "[%s]" (String.concat "; " (List.map (show target) (Native.elements list)))
  | Constructor (tag, []) -> Standard.written tag
  | Constructor (tag, [ v ]) -> tag ^ " " ^ Text.argument (show target v)
  | Constructor (tag, parts) -> tag ^ " " ^ show target (Together parts)
  | Together values -> "(" ^ String.concat ", " (List.map (show target) values) ^ ")"
  | Record fields ->
    Printf.sprintf "{ %s }" (String.concat "; " (List.map (fun (label, v) -> label ^ " = " ^ show target v) fields))
  | Optional None -> "None"
  | Optional (Some v) -> "Some " ^ Text.argument (show target v)
  | Integer n when Z.equal n target.maximum -> "max_int"
  | Integer n when Z.equal n target.minimum -> "min_int"
  | Integer n when Z.equal n (Z.neg target.maximum) -> "(-max_int)"
  | Integer n -> Z.to_string n
  | Function { usual; except; arity } -> Native.lambda ~show:(show target) ~usual ~except arity
  | Array { length; default = Character _; _ } as text when Z.leq length (Z.of_int 64) ->
    Printf.sprintf "%S" (String.init (Z.to_int length) (Native.byte text))
  | Array { length; _ } when Z.sign length = 0 -> "[: :]"
  | Array { length; default; cells } when Z.leq length (Z.of_int 8) ->
    let cell i = show target (Option.value (List.assoc_opt (Z.of_int i) cells) ~default) in
    Printf.sprintf "[: %s :]" (String.concat "; " (List.init (Z.to_int length) cell))
  | Array { length; default; cells } ->
    let cell (i, v) = Printf.sprintf "%s = %s" (Z.to_string i) (show target v) in
    let parts = [ "length " ^ Z.to_string length; "default " ^ show target default ] @ List.map cell cells in
    let kind = match default with Character _ -> "string" | _ -> "iarray" in
    Printf.sprintf "%s(%s)" kind (String.concat ", " parts)

(* A proof is about strings of any length up to [max_int]. No computer can hold most of those, so
   they are no use as an example. *)
let rec too_long (target : Target.t) : Native.value -> bool = function
  | Array { length; default = Character _; _ } -> Z.gt length (Target.string_limit target)
  | Array { default; cells; _ } -> List.exists (too_long target) (default :: List.map snd cells)
  | Constructor (_, parts) | Together parts -> List.exists (too_long target) parts
  | Record fields -> List.exists (fun (_, part) -> too_long target part) fields
  | Optional (Some v) -> too_long target v
  | Boolean _ | Character _ | Integer _ | Optional None | Function _ -> false

(* What the author calls a function. One that was inside another has a name like [bill_go], or
   [bill_fold_left] for [List.fold_left]. Its number says whether it was a loop. *)
let rec called (f : func) =
  match f.generic, f.inside with
  | Some name, inside -> called { f with name; generic = None; inside = if inside = Some name then None else inside }
  | None, None -> f.name
  | None, Some outer ->
    let own = own_name f and is prefix = String.starts_with ~prefix f.uid in
    (* Those that take no function are the same everywhere, and all uses share one copy. *)
    let same = [ "length"; "append"; "rev"; "rev_append"; "mem"; "mem_assoc"; "assoc_opt"; "nth_opt"; "concat"; "take"; "drop"; "split"; "is_empty";
                 "compare_lengths"; "compare_length_with"; "combine" ] in
    let part = if is "loop." then Some "loop" else Loops_apart.word f in
    if part <> None then Printf.sprintf "The %s in %s" (Option.get part) outer else if is "List." && List.mem own same then "List." ^ own else Printf.sprintf "%s%s in %s" (if is "List." then "List." else "") own outer

let is_loop (f : func) = String.starts_with ~prefix:"loop." f.uid
let mention f = if is_loop f || Loops_apart.word f <> None then String.uncapitalize_ascii (called f) else called f

(* The rules of a function inside another one have names that nobody wrote. *)
let hidden functions name =
  match List.assoc_opt name functions with
  | Some ({ func; _ } : Resolved.definition) when func.inside <> None -> Some func
  | _ -> None

let problem functions target (fault : Native.fault) =
  let number n = show target (Integer n) in
  let test predicate arguments = Printf.sprintf "%s(%s)" predicate (String.concat ", " (List.map (show target) arguments)) in
  match fault with
  | Overflow { operands = [ a ]; wrapped; _ } -> Printf.sprintf "-(%s) wraps to %s" (number a) (number wrapped)
  | Overflow { operator; operands; wrapped } ->
    let left, right = match operands with [ a; b ] -> number a, number b | _ -> invalid_arg "Explain.problem" in
    let right = if String.starts_with ~prefix:"-" right then "(" ^ right ^ ")" else right in
    Printf.sprintf "%s %s %s wraps to %s" left operator right (number wrapped)
  | Division_by_zero left -> Printf.sprintf "dividing %s by zero raises Division_by_zero" (Z.to_string left)
  | Bounds { index; length; text } ->
    Printf.sprintf "index %s is outside %s of length %s" (Z.to_string index) (if text then "a string" else "an array") (Z.to_string length)
  | Missing_option -> "Option.get receives None"
  | False_assertion -> "the assertion is false"
  | Broken_requirement { callee; predicate; arguments } when hidden functions predicate <> None ->
    let name = match hidden functions callee with Some f -> mention f | None -> callee in
    Printf.sprintf "%s can't take %s" name (String.concat ", " (List.map (show target) arguments))
  | Broken_requirement { callee; predicate; arguments } ->
    Printf.sprintf "the call to %s requires %s" callee (test predicate arguments)
  | Broken_round bindings ->
    "the invariant is false before a round with " ^ String.concat ", " (List.map (fun (name, v) -> name ^ " = " ^ show target v) bindings)
  | Broken_promise { predicate; arguments } when hidden functions predicate <> None ->
    "it returns " ^ show target (List.nth arguments (List.length arguments - 1))
  | Broken_promise { predicate; arguments } -> "the result violates " ^ test predicate arguments
  | Broken_invariant { visited; predicate; arguments } ->
    let stage = match visited with
      | 0 -> "at the initial value" | 1 -> "after 1 element" | n -> Printf.sprintf "after %d elements" n in
    Printf.sprintf "the invariant %s fails %s" (test predicate arguments) stage
  | Broken_step { before; after; predicate; arguments } ->
    let plain : Native.value -> _ = function Integer n -> Z.to_string n | v -> show target v in
    Printf.sprintf "the change from %s to %s violates %s" (plain before) (plain after) (test predicate arguments)
  | Wrong_search { rule; predicate; returned; expected } ->
    let what = if rule = First then "the first match of" else "a scan using" in
    Printf.sprintf "it returned %s but %s %s gives %s" (show target returned) what predicate (show target expected)
  | Difference { reference; returned; expected } ->
    Printf.sprintf "it returned %s where %s returned %s" (show target returned) reference (show target expected)
  | Raises name -> "it raises " ^ name
  | False_property -> "the checked property returns false"

(* What is missing when a fold has no wrong run on a short array. *)
let fold_help f phase =
  let invariant =
    match rule Invariant f with
    | Some r -> Printf.sprintf " The invariant %s may be too weak." r.predicate
    | None ->
      " Try [@@vox.invariant keeps] with a Boolean function keeps taking the same inputs, then the number visited \
       and the current accumulator." in
  if phase = Start then ""
  else invariant ^ " No example was found starting from the initial value on a short input."

(* Where to show a problem with this expression. A guess in front of it is not to blame. *)
let rec place (at : expr) =
  match at.term with
  | Assert { check; body; _ } when Program.guessed check -> place body
  | Assert { check; _ } | Unreachable { check; _ } -> check
  | _ -> at.span

(* [f] fails with these values. *)
let counterexample ~file span (f : func) bindings problem replay =
  let native = if Replay.callable f then Issue.Replay (replay ()) else Unreachable in
  let note = if f.reach <> Abstract then "" else
    " A type here is abstract, so maybe no program makes this value. If so, say which values are right with [@@vox.requires]." in
  Issue.raise_ ~native ~file ~code:"V110" ~category:"counterexample" span "%s with %s fails because %s.%s" f.name (String.concat ", " bindings) problem note

(* Run a function on likely inputs, and report the first thing that goes wrong and is [relevant]. *)
let try_samples ~file ~libraries ~layouts ~(authored : Authored.t) target functions ~literals ~relevant (func : func) =
  let fails inputs =
    let faults = Option.value (Native.faults ~libraries ~layouts target functions func inputs) ~default:[] in
    List.find_opt relevant faults in
  let show_ (inputs, (found : Native.report)) =
    let inputs, found = Smaller.example target ~literals layouts func.inputs ~fails inputs found in
    let shown (inputs, (found : Native.report)) =
      let func = Authored.func authored func and functions = authored.functions in
      let name i p = match p.shape with Bind { name; _ } -> name | _ -> Printf.sprintf "arg%d" (i + 1) in
      let bindings = List.map2 (fun name v -> Printf.sprintf "%s = %s" name (show target v)) (List.mapi name func.params) inputs in
      let unit_name = String.capitalize_ascii (Filename.remove_extension (Filename.basename file)) in
      counterexample ~file (place found.at) func bindings (problem functions target found.fault)
        (fun () -> Replay.make { target; layouts = authored.layouts; functions; libraries; unit_name } func inputs [] None found.fault) in
    Option.iter shown (Authored.fault authored ~libraries target func inputs found) in
  if schedule func = None then
    Option.iter show_
      (List.find_map (fun inputs -> Option.map (fun found -> inputs, found) (fails inputs)) (Samples.inputs target ~literals layouts func))

(* Look for inputs with which a function never ends. There is nothing to run for them later. *)
let endless ~file ~libraries ~layouts ~(authored : Authored.t) target functions (f : func) =
  let reached = Samples.reach (List.map (fun (_, (d : Resolved.definition)) -> d.func) functions) [ f.name ] in
  let literals = Samples.literals reached in
  let accepted inputs = match rule Requires f with
    | None -> true
    | Some r -> Native.holds (Native.start ~libraries ~layouts target functions) r.predicate inputs in
  let fails inputs =
    match accepted inputs && Native.repeats ~libraries ~layouts target functions f inputs with
    | true -> Some ()
    | false | exception (Native.Stopped _ | Native.Endless) -> None in
  let show_ inputs =
    let inputs, () = Smaller.example target ~literals layouts f.inputs ~fails inputs () in
    let func = Authored.func authored f in
    let name i p = match p.shape with Bind { name; _ } -> name | _ -> Printf.sprintf "arg%d" (i + 1) in
    let bindings = List.map2 (fun name v -> Printf.sprintf "%s = %s" name (show target v)) (List.mapi name func.params) inputs in
    Issue.raise_ ~native:Endless ~file ~code:"V110" ~category:"counterexample" f.span
      "%s with %s never ends, because it calls itself with the same arguments again." func.name (String.concat ", " bindings) in
  if f.inside = None && f.generic = None then
    Option.iter show_ (List.find_opt (fun inputs -> fails inputs <> None) (Samples.inputs target ~literals layouts f))

(* [at] is the expression whose safety, or whose result, could not be proved. *)
let failure ~file ~libraries ~layouts ~(authored : Authored.t) ~limit ~phase target functions (goal : Goal.t) arguments path missing ~at reason =
  let f = goal.func in
  let operation = Option.map (fun loop -> loop.operation) (traversal f) in
  let span = place at in
  (* An example has to be small enough to run. *)
  let runs inputs =
    let length =
      match goal.loop with
      | None -> Z.zero
      | Some { array; _ } ->
        let place = List.find_index (( = ) (Path.Buffer array)) goal.inputs in
        match List.nth inputs (Option.get place) with Native.Array { length; _ } -> length | _ -> Z.zero in
    match operation, goal.loop with
    | Some (Fold _), _ -> Z.leq length (Z.of_int longest_fold)
    | Some (Search _), _ | _, Some { point = Some _; _ } -> Z.leq length (Z.of_int limit)
    | _ -> true in
  let long = ref false in
  let confirmed (inputs, position) =
    let position = match operation with Some (Search _ | Fold _) -> None | _ -> position in
    if not (runs inputs) then None
    else
      let faults = Option.value (Native.faults ~libraries ~layouts ?position target functions f inputs) ~default:[] in
      let found = List.find_opt (fun (r : Native.report) -> r.at == at) faults in
      if found <> None && List.exists (too_long target) inputs then (long := true; None)
      else Option.map (fun report -> inputs, position, report) found in
  (* The solver looks for an input that takes this path. If it finds none, try likely ones. *)
  let literals = List.filter_map (fun (name, n) -> if List.mem_assoc name Digits.limits then None else Some n) goal.anchors in
  (* A function inside this one, or next to it, or one that these call may wait for a number that this
     proof never mentions. *)
  let root = Option.value f.inside ~default:f.name in
  let near = List.filter (fun (name, (d : Resolved.definition)) -> name = root || d.func.inside = Some root) functions in
  let reached = Samples.reach (List.map (fun (_, (d : Resolved.definition)) -> d.func) functions) (List.map fst near) in
  let literals = List.sort_uniq Z.compare (literals @ Samples.literals reached) in
  let sampled () =
    if operation <> None || goal.loop <> None then None
    else List.find_map (fun inputs -> confirmed (inputs, None)) (Samples.inputs target ~literals layouts f) in
  let example =
    if phase <> None then None
    else
      match Seq.find_map confirmed (Example.inputs ~literals ~layouts target goal arguments path missing) with
      | None -> sampled ()
      | found -> found in
  let simplest (inputs, position, report) =
    let fails inputs = Option.map (fun (_, _, report) -> report) (confirmed (inputs, position)) in
    let inputs, report = Smaller.example target ~literals layouts f.inputs ~fails inputs report in
    Option.map (fun (inputs, report) -> inputs, position, report) (Authored.fault authored ~libraries ?position target f inputs report) in
  let try_samples = try_samples ~file ~libraries ~layouts ~authored target functions ~literals in
  (* A function that was written inside another one can only be called from there. Look for a call
     of the outer one that goes wrong at the same place. *)
  let outer = Option.map (fun name -> (List.assoc name functions).Resolved.func) f.inside in
  Option.iter (try_samples ~relevant:(fun r -> r.at == at)) outer;
  let example = Option.bind example simplest in
  (* The proof stops at the first gap, but the program may go wrong at another place. *)
  let whole = Option.value outer ~default:f in
  let within (r : Native.report) = whole.span.first <= (place r.at).first && (place r.at).last <= whole.span.last in
  if (example = None || outer <> None) && phase = None && operation = None && goal.loop = None then try_samples ~relevant:within whole;
  let f = Authored.func authored f and functions = authored.functions in
  match example with
  | Some (inputs, _, { fault; _ }) when f.inside <> None ->
    let name i p = match p.shape with Bind { name; _ } -> name | _ -> Printf.sprintf "arg%d" (i + 1) in
    let bindings = List.map2 (fun name v -> Printf.sprintf "%s = %s" name (show target v)) (List.mapi name f.params) inputs in
    let fold = String.ends_with ~suffix:"_fold_left" f.name && from_list f in
    Issue.raise_ ~file ~code:"V302" ~category:"proof" span
      "%s needs a proof of %s. It would go wrong with %s because %s. Vox found no such call, but can't rule it out. %s" (called f) reason
      (String.concat ", " bindings) (problem functions target fault)
      (if fold then
         Printf.sprintf "Say what stays true with [@@vox.invariant keeps] on %s. The function keeps takes the same inputs and then the accumulator."
           (Option.get f.inside)
       else if is_loop f then
         Printf.sprintf "Say what stays true with [@@vox.invariant keeps] on %s. The function keeps takes the same inputs, then the index of a for loop, and then each reference that the loop assigns."
           (Option.get f.inside)
       else
         match Loops_apart.word f with
         | Some word -> Printf.sprintf "Give the %s a function of its own, and say what that accepts with [@@vox.requires]." word
         | None -> "Move the function to the top level, and say what it accepts with [@@vox.requires].")
  | Some (inputs, position, { fault; searched; visited; _ }) ->
    let name i p = match p.shape with Bind { name; _ } -> name | _ -> Printf.sprintf "arg%d" (i + 1) in
    let binding (i, p) v = Printf.sprintf "%s = %s" (name i p) (show target v) in
    let bindings = List.map2 binding (List.mapi (fun i p -> i, p) f.params) inputs in
    let slot = match operation with Some (Fill _) -> "output slot" | _ -> "callback position" in
    let round = match operation with Some (Fold { counter = true; _ }) -> "loop index" | _ -> "fold index" in
    let place label = Option.map (fun i -> Printf.sprintf "%s %s" label i) in
    let supplied = match schedule f with Some s -> List.map fst (supplied s) | None -> [] in
    let settings = List.map (fun name -> if name = "jobs" then "~jobs:2" else "~grain:1") supplied in
    (* A worker computes a whole range of positions. *)
    let range i =
      match operation, goal.loop with
      | Some (Fill { ranges = Some s; _ }), Some { array; _ } ->
        let grain = match s.grain with Fixed n -> n | Given _ -> Z.one in
        let length = List.fold_left2 (fun length input v ->
          match v with Native.Array a when input = Path.Buffer array -> a.length | _ -> length) Z.zero goal.inputs inputs in
        let start = Z.mul (Z.div i grain) grain in
        Printf.sprintf " in range [%s, %s)" (Z.to_string start) (Z.to_string (Z.min length (Z.add start grain)))
      | _ -> "" in
    let bindings = if settings = [] then bindings else String.concat " " settings :: bindings in
    let places =
      [ place slot (Option.map (fun i -> Z.to_string i ^ range i) position); place "search position" (Option.map string_of_int searched);
        place round (Option.map string_of_int visited) ] in
    let unit_name = String.capitalize_ascii (Filename.remove_extension (Filename.basename file)) in
    counterexample ~file span f (bindings @ List.filter_map Fun.id places) (problem functions target fault)
      (fun () -> Replay.make { target; layouts = authored.layouts; functions; libraries; unit_name } f inputs settings (Option.map Z.to_int position) fault)
  | None ->
    let kind = match operation with Some (Fold { counter = true; _ }) -> "loop" | _ -> "fold" in
    let part = match phase with
      | None -> ""
      | Some Start -> "initial value" | Some Induction -> "induction step" | Some Return -> "return value" in
    let reason = if phase = None then reason else Printf.sprintf "%s for the %s's %s" reason kind part in
    (* Each promised function that this path has called, in order. *)
    let promises = Promise.merge [ List.rev_map (fun ((call : Path.call), _) -> call.promise) path.answers ] in
    let known (p : Promise.t) =
      let ruled = p.unit_name <> "" || rule Ensures (stated (List.assoc p.promised functions).Resolved.func) <> None in
      let own = if p.unit_name = "" then List.assoc_opt p.promised functions else None in
      if (match own with Some { func; _ } -> Equality.meaning func || makes func | None -> false) then "" else
      let inside = match own with Some { func; _ } -> func.inside <> None && func.generic = None | None -> false in
      let apart = Option.bind own (fun d -> Option.map (fun _ -> mention d.func) (Loops_apart.word d.func)) in
      if apart <> None then
        Printf.sprintf " Vox knows too little about %s. A simpler property of it in front of this one may help." (Option.get apart)
      else if not ruled && inside then
        Printf.sprintf " Vox doesn't look inside %s from here. To say what it returns, move it to the top level and add [@@vox.ensures]."
          (called (Option.get own).func)
      else if not ruled then
        Printf.sprintf " Say what %s returns with [@@vox.ensures], because Vox doesn't look inside a function that calls itself." (match own with Some d -> called d.func | None -> p.promised)
      else
        let name = match own with Some d -> mention d.func | None -> p.unit_name ^ "." ^ p.promised in
        Printf.sprintf " Vox knows only the rule of %s here, not its definition." name in
    let once texts = List.rev (List.fold_left (fun seen text -> if List.mem text seen then seen else text :: seen) [] texts) in
    let promises = String.concat "" (once (List.map known promises)) in
    let search = match operation with
      | Some (Search _) ->
        " This check tries every live position. No failing search was reproduced from the start of the input."
      | _ -> "" in
    let fold = Option.fold ~none:"" ~some:(fold_help f) phase in
    let help = if f.public then Printf.sprintf " Use vox model %s --goal %s for a template." file f.name else "" in
    let long = if !long then
        " It goes wrong with a string that is too long for any computer. If nothing else is wrong, say how long the strings can be with [@@vox.requires]."
      else "" in
    Issue.raise_ ~file ~code:"V302" ~category:"proof" span "%s needs a proof of %s.%s%s%s%s%s" (called f) reason long promises search fold help
