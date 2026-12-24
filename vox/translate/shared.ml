(* One function for the parts that say the same.

   Every [@] and [List.rev] in the source becomes a function of its own. A property about one of
   them would then say nothing about the next. *)
open Program

(* [List.length], and the rule of each copy that its result isn't negative. *)
let is_length (f : func) = String.starts_with ~prefix:"List." f.uid && List.mem (own_name f) [ "length"; "length_after" ]

(* A function that nobody else can see, and that no rule is about. *)
let plain (f : func) = f.inside <> None && (not f.public) && f.check = None && f.law = None && (f.rules = [] || is_length f) && f.gate = None

(* What the function does, without its name and places, and with its variables in order. *)
let meaning (f : func) =
  let nowhere = { Issue.line = 0; column = 0 } in
  let numbers = Hashtbl.create 16 in
  let variable { slot; _ } =
    if not (Hashtbl.mem numbers slot) then Hashtbl.replace numbers slot (Hashtbl.length numbers);
    { slot = Hashtbl.find numbers slot; name = "" } in
  let func name = if name = f.name then "" else name in
  let f = Rename.func { Rename.nothing with func; variable; place = (fun _ -> { Issue.first = nowhere; last = nowhere }) } f in
  { f with uid = ""; inside = None; sites = [] }

let rec declarations ?(may = fun _ -> true) all =
  let rec twins known = function
    | f :: rest when plain f && may f ->
      let key = meaning f in
      (match List.find_opt (fun (other, _) -> other = key) known with
       | Some (_, name) -> (f.name, name) :: twins known rest
       | None -> twins ((key, f.name) :: known) rest)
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
    declarations ~may (List.filter_map one all)
