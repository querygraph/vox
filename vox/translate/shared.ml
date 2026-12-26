(* One function for the parts that say the same.

   Every [@] and [List.rev] in the source becomes a function of its own. A property about one of
   them would then say nothing about the next. *)
open Program

(* [List.length], and the rule of each copy that its result isn't negative. *)
let is_length (f : func) = from_list f && List.mem (own_name f) [ "length"; "length_after" ]

(* A function of [List] that Vox gives a rule about its answer. Its copies all have the same one. *)
let is_promised (f : func) = is_length f || (from_list f && List.mem (own_name f) [ "find_opt"; "find_opt_after" ])

(* A function of [List] that never needs a rule about its integers. It only compares elements, which can
   be strings, or it tests a number before it takes one away. *)
let is_safe (f : func) =
  let safe = [ "mem"; "mem_assoc"; "assoc_opt"; "remove_assoc"; "take"; "drop"; "nth_opt"; "compare_lengths"; "compare_length_with" ] in
  is_length f || (from_list f && List.mem (own_name f) safe)

(* A function that nobody else can see, and that no rule is about. *)
let plain (f : func) = f.inside <> None && (not f.public) && f.check = None && f.law = None && (f.rules = [] || is_promised f) && f.gate = None

(* What the function does, without its name and places, and with its variables in order. *)
let meaning (f : func) =
  let nowhere = { Issue.line = 0; column = 0 } in
  let numbers = Hashtbl.create 16 in
  let variable { slot; _ } =
    if not (Hashtbl.mem numbers slot) then Hashtbl.replace numbers slot (Hashtbl.length numbers);
    { slot = Hashtbl.find numbers slot; name = "" } in
  let func name = if name = f.name then "" else name in
  let f = Rename.func { Rename.nothing with func; variable; place = (fun _ -> { Issue.first = nowhere; last = nowhere }) } f in
  { f with uid = ""; inside = None; generic = None; sites = [] }

(* Is [f] the function [g] for some types? *)
let is_instance (g : func) f =
  f.arity = 0 && g.arity > 0
  && match Instance.matching ~arity:g.arity (g.inputs @ [ g.output ]) (f.inputs @ [ f.output ]) with
     | Some types -> meaning { (Rename.func { Rename.nothing with ty = Instance.apply types } g) with arity = 0 } = meaning f
     | None -> false

(* With [types], a function also gives way to an earlier one that does the same for any types. *)
let rec declarations ?(types = false) ?(may = fun _ -> true) all =
  let rec twins known = function
    | f :: rest when plain f && may f ->
      let key = meaning f in
      (match List.find_opt (fun (other, g) -> other = key || (types && is_instance g f)) known with
       | Some (_, g) -> (f.name, g.name) :: twins known rest
       | None -> twins ((key, f) :: known) rest)
    | _ :: rest -> twins known rest
    | [] -> [] in
  match twins [] (functions all) with
  | [] -> all
  | twins ->
    let func name = Option.value (List.assoc_opt name twins) ~default:name in
    let one = function
      | Function_def f when List.mem_assoc f.name twins -> None
      | d ->
        (match Rename.declaration { Rename.nothing with func } d with
         | Function_def f -> Some (Function_def { f with inside = Option.map func f.inside })
         | d -> Some d) in
    (* Two functions that call twins can be twins now. *)
    declarations ~types ~may (List.filter_map one all)
