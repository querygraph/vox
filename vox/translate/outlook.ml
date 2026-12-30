(* What can a definition still return on this path?

   A path knows some tests and constructors already, so a definition with many cases may have only one
   left here. This says what is left before any proof is written. It is a guess about work, and no proof
   depends on it. *)
open Prove

(* More than this is just many. *)
let many = 8

(* A value that is known on the path, or nothing. Something can come out more than once, if several
   cases lead to it. *)
type outcome = Path.value option

let shorten all = List.filteri (fun i _ -> i < many) all

(* What this expression can be. [known] has the values of its variables. *)
let outcomes t (path : Path.t) known (e : Resolved.expr) : outcome list =
  let same ty a b = spell t ty a = spell t ty b in
  let bit = function
    | Path.Opaque name -> Option.fold ~none:(Path.Opaque name) ~some:(fun (b, _) -> Path.Bit b) (Path.bit path name)
    | value -> value in
  let made : outcome -> _ = function
    | Some (Made (tag, parts)) -> Some (tag, parts)
    | Some (Unknown { text; _ }) -> Option.map (fun (tag, parts, _) -> tag, parts) (List.assoc_opt text path.tags)
    | _ -> None in
  (* [shared] has the cases that several arms of a match have in common. *)
  let rec go known shared (e : Resolved.expr) : outcome list =
    let each f all = shorten (List.concat_map f all) in
    let all parts = List.fold_right (fun part rest -> each (fun one -> List.map (List.cons one) rest) (go known shared part)) parts [ [] ] in
    let choose test yes no =
      each (function
        | Some (Path.Bit b) -> if b then yes () else no ()
        | _ -> yes () @ no ()) test in
    match e.node with
    | Boolean b -> [ Some (Bit b) ]
    | Var slot -> [ Option.map bit (Option.join (List.assoc_opt slot known)) ]
    (* One number, whichever it is. A sum that stops at [max_int] is such a choice. *)
    | Choose (test, _, _) when Resolved.ty e = Program.int -> List.map (fun _ -> None) (go known shared test)
    | Choose (test, yes, no) -> choose (go known shared test) (fun () -> go known shared yes) (fun () -> go known shared no)
    | Make (tag, parts) ->
      List.map (fun parts -> if List.mem None parts then None else Some (Path.Made (tag, List.map Option.get parts))) (all parts)
    | Is { tag; operand } ->
      List.map (fun value -> Option.map (fun (other, _) -> Path.Bit (other = tag)) (made value)) (go known shared operand)
    | Switch { subject; arms } ->
      let arm parts (_, slots, body) =
        let bind i slot = Option.map (fun slot -> slot, Option.bind parts (fun parts -> List.nth_opt parts i)) slot in
        go (List.filter_map Fun.id (List.mapi bind slots) @ known) shared body in
      each (fun value ->
        match made value with
        | Some (tag, parts) -> List.concat_map (arm (Some parts)) (List.filter (fun (other, _, _) -> other = tag) arms)
        | None -> List.concat_map (arm None) arms) (go known shared subject)
    | Share { label; default; body } -> go known ((label, fun () -> go known shared default) :: shared) body
    | Otherwise label -> (match List.assoc_opt label shared with Some default -> default () | None -> [ None ])
    | Bind (Some slot, value, body) -> each (fun value -> go ((slot, value) :: known) shared body) (go known shared value)
    | Bind (None, _, body) | Assert (_, body) -> go known shared body
    | Unreachable _ -> []
    | Call { callee = { body = Compute body; _ } as callee; args; types; library = None; _ } when not callee.func.recursive ->
      let slots = List.map Resolved.slot callee.func.params in
      let enter args = List.filter_map (fun (slot, value) -> Option.map (fun slot -> slot, value) slot) (List.combine slots args) in
      each (fun args -> go (enter args) [] (Resolved.instantiate types body)) (all args)
    | Call { callee; args; types; _ } -> List.map (answer callee types) (all args)
    | _ -> List.map (fun _ -> None) (all (Resolved.children e))
  (* What an earlier call with these arguments returned. *)
  and answer (callee : Resolved.definition) types args =
    let fits (ty, arg) other = match arg with Some value -> same ty value other | None -> false in
    let made ((call : Path.call), (answer : Path.answer)) =
      call.promise.unit_name = "" && call.promise.promised = callee.func.name && call.types = types
      && List.for_all2 fits (List.combine callee.func.inputs args) answer.inputs in
    Option.map (fun (_, (answer : Path.answer)) -> bit answer.value) (List.find_opt made path.answers) in
  go known [] e

(* What a property can say for these arguments. *)
let answers t (d : Resolved.definition) args path =
  let given = List.filter_map (fun (p, value) -> Option.map (fun slot -> slot, Some value) (Resolved.slot p)) (List.combine d.func.params args) in
  match d.body with Compute body -> outcomes t path given body | _ -> [ None ]

(* Is it known to be true already? Then it says nothing new. *)
let certain t d args path =
  let answers = answers t d args path in
  answers <> [] && List.for_all (fun answer -> answer = Some (Path.Bit true)) answers

(* Does it say one thing here, without making more than one path? A path where it is false ends at once. *)
let single t d args path =
  let possible = List.filter (fun answer -> answer <> Some (Path.Bit false)) (answers t d args path) in
  List.compare_length_with possible 1 <= 0
