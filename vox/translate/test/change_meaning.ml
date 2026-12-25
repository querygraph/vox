(* Change one operation of a resolved program at a time. [Meaning] has to notice, unless the
   changed program gives the same answers. That happens a lot, for instance in a property that is
   always true, so ask for three changes in four. SHOW=1 lists the others.

   The cases of a function are another way to write its body, and [Cases] compares the two without
   running them. It has to notice every change. *)
open Vox_translate
module J = Yojson.Safe.Util

let others (e : Resolved.expr) : Resolved.node list =
  match e.node with
  | Integer n -> [ Integer (Z.succ n) ]
  | Text s -> [ Text (s ^ "x") ]
  | Boolean b -> [ Boolean (not b) ]
  | Limit Up -> [ Limit Down ]
  | Limit Down -> [ Limit Up ]
  | Step s -> [ Step { s with step = (if s.step = Up then Down else Up) }; Step { s with wraps = not s.wraps } ]
  | Arithmetic a ->
    [ Arithmetic { a with op = (if a.op = Plus then Minus else Plus) }; Arithmetic { a with wraps = not a.wraps };
      Arithmetic { a with left = a.right; right = a.left } ]
  | Scale s -> [ Scale { s with factor = Z.succ s.factor } ]
  | Multiply (a, b) -> [ Multiply (a, a); Arithmetic { op = Plus; wraps = false; left = a; right = b } ]
  | Divide d ->
    [ Divide { d with left = d.right; right = d.left };
      Divide { d with part = (if d.part = Quotient then Remainder else Quotient) } ]
  | Compare (op, a, b) ->
    let other = match op with Less -> Resolved.At_most | At_most -> Less | Equal -> At_most in
    [ Compare (other, a, b); Compare (op, b, a) ]
  | Choose (a, b, c) -> [ Choose (a, c, b) ]
  | Is { tag = _; operand } -> [ Is { tag = "Other"; operand } ]
  | Bind (_, _, body) when (match body.node with Var _ -> true | _ -> false) -> []
  | Field f when f.index > 0 && (match Resolved.ty f.base with Tuple types -> List.hd types = e.source.ty | _ -> false) -> [ Field { f with index = 0 } ]
  | Switch { subject; arms = (a, [], yes) :: (b, [], no) :: rest } -> [ Switch { subject; arms = (a, [], no) :: (b, [], yes) :: rest } ]
  | Switch { subject; arms = [ (a, x, yes); (b, y, no) ] } when Fragment.option (Resolved.ty subject) ->
    let default : Resolved.expr = if x = [] then yes else no in
    [ Switch { subject; arms = [ a, x, default; b, y, default ] } ]
  | Assert (_, body) -> [ body.node ]
  | Call ({ guard = Some _; _ } as c) -> [ Call { c with guard = None } ]
  | Again { callee; guard; args } ->
    let last = List.nth args (List.length args - 1) in
    (if guard = None then [] else [ Resolved.Again { callee; guard = None; args } ])
    @ if Resolved.ty (List.hd args) = e.source.ty then [ (List.hd args).node ] else if Resolved.ty last = e.source.ty then [ last.node ] else []
  | _ -> []

(* Every program with one change in it. *)
let rec changes ?(others = others) (e : Resolved.expr) : Resolved.expr list =
  let here = List.map (fun node -> { e with node }) (others e) in
  let inside part build = List.map (fun part -> { e with Resolved.node = build part }) (changes ~others part) in
  let below : Resolved.expr list =
    match e.node with
    | Step s -> inside s.operand (fun operand -> Step { s with operand })
    | Scale s -> inside s.operand (fun operand -> Scale { s with operand })
    | Arithmetic a -> inside a.left (fun left -> Arithmetic { a with left }) @ inside a.right (fun right -> Arithmetic { a with right })
    | Divide d -> inside d.left (fun left -> Divide { d with left }) @ inside d.right (fun right -> Divide { d with right })
    | Multiply (a, b) -> inside a (fun a -> Multiply (a, b)) @ inside b (fun b -> Multiply (a, b))
    | Compare (op, a, b) -> inside a (fun a -> Compare (op, a, b)) @ inside b (fun b -> Compare (op, a, b))
    | Choose (a, b, c) ->
      inside a (fun a -> Choose (a, b, c)) @ inside b (fun b -> Choose (a, b, c)) @ inside c (fun c -> Choose (a, b, c))
    | Bind (x, a, b) -> inside a (fun a -> Bind (x, a, b)) @ inside b (fun b -> Bind (x, a, b))
    | Read (a, b) -> inside b (fun b -> Read (a, b))
    | Assert (a, b) -> inside a (fun a -> Assert (a, b)) @ inside b (fun b -> Assert (a, b))
    | Again c -> List.concat (List.mapi (fun i part -> inside part (fun part -> Resolved.Again { c with args = List.mapi (fun j other -> if i = j then part else other) c.args })) c.args)
    | Succeed a -> inside a (fun a -> Succeed a)
    | Make (tag, parts) -> List.concat (List.mapi (fun i part -> inside part (fun part -> Resolved.Make (tag, List.mapi (fun j other -> if i = j then part else other) parts))) parts)
    | Is i -> inside i.operand (fun operand -> Is { i with operand })
    | Field f -> inside f.base (fun base -> Field { f with base })
    | Switch s ->
      let arm i (tag, slots, body) =
        inside body (fun body -> Switch { s with arms = List.mapi (fun j arm -> if i = j then tag, slots, body else arm) s.arms }) in
      List.concat (List.mapi arm s.arms)
    | Share s -> inside s.body (fun body -> Share { s with body }) @ inside s.default (fun default -> Share { s with default })
    | _ -> [] in
  here @ below

let bodies : Resolved.body -> Resolved.body list = function
  | Compute e -> List.map (fun e -> Resolved.Compute e) (changes e)
  | Each a -> List.map (fun item -> Resolved.Each { a with item }) (changes a.item)
  | Fold f ->
    List.map (fun step -> Resolved.Fold { f with step }) (changes f.step)
    @ List.map (fun seed -> Resolved.Fold { f with seed }) (changes f.seed)
  | Search s -> List.map (fun test -> Resolved.Search { s with test }) (changes s.test)
  | Map _ | Entry _ -> []

(* The same function with one change in its cases. It can also take the matched value for another one
   of the same type. *)
let cases (d : Resolved.definition) =
  let changed ({ places; cases } : Resolved.structure) =
    let matched shapes (e : Resolved.expr) =
      let whole place (shape : Resolved.shape) = match shape.slot, e.node with
        | Some slot, (Make (_, _ :: _) | Again _ | Call _) when List.nth d.func.inputs place = Resolved.ty e -> [ Resolved.Var slot ]
        | _ -> [] in
      others e @ List.concat (List.map2 whole places shapes) in
    let one i (shapes, body) =
      let replace body = { Resolved.places; cases = List.mapi (fun j case -> if i = j then shapes, body else case) cases } in
      List.map replace (changes ~others:(matched shapes) body) in
    List.concat (List.mapi one cases) in
  List.map (fun s -> { d with structure = Some s }) (Option.fold ~none:[] ~some:changed d.structure)

let noticed = ref 0 and missed = ref [] and refused = ref 0 and accepted = ref []

let literals functions =
  let rec of_expr (e : Resolved.expr) =
    (match e.node with Integer n -> [ n ] | Scale { factor; _ } -> [ factor ] | _ -> []) @ List.concat_map of_expr (Resolved.children e) in
  List.concat_map (fun (d : Resolved.definition) -> List.concat_map of_expr (Resolved.parts d.body)) functions

let modules line =
  let input = J.member "input" (Yojson.Safe.from_string line) in
  let file = J.to_string (J.member "name" input) in
  let report = Decode.report (J.member "report" input) in
  match Translate.translate ~cases:4096 { file; report; uses = []; offered = false; laws = [] } with
  | exception _ -> ()
  | { contents = { client; machine; _ }; _ } ->
    let functions = List.map (fun (d : Resolved.definition) -> d.func.name, d) machine in
    let layouts = Layouts.make client and literals = literals machine in
    let compare_ = Meaning.compare_ ~file ~libraries:[] ~layouts ~authored:(Vox_translate.Authored.same ~layouts functions) ~literals (Target.of_report report) functions in
    let change (d : Resolved.definition) =
      let attempt body =
        match compare_ { d with body; structure = None } with
        | () -> missed := (file, d.func.name, body) :: !missed
        | exception Issue.Found { code = "V501"; _ } -> incr noticed in
      List.iter attempt (bodies d.body);
      let judge changed = if Cases.faithful changed then accepted := (file, d.func.name) :: !accepted else incr refused in
      if not (Cases.faithful d) then accepted := (file, d.func.name ^ " unchanged") :: !accepted;
      List.iter judge (cases d) in
    List.iter change machine

let () =
  let read path = String.split_on_char '\n' (In_channel.with_open_bin path In_channel.input_all) in
  let start = Unix.gettimeofday () in
  List.iter (fun path -> List.iter modules (List.filter (( <> ) "") (read path))) (List.tl (Array.to_list Sys.argv));
  Printf.printf "%d changes noticed, %d with the same answers, %.1f s\n" !noticed (List.length !missed) (Unix.gettimeofday () -. start);
  Printf.printf "%d changes of cases noticed, %d not\n" !refused (List.length !accepted);
  List.iter (fun (file, name) -> Printf.printf "%s %s\n" file name) !accepted;
  if !accepted <> [] || !refused = 0 then exit 1;
  if 4 * !noticed < 3 * (!noticed + List.length !missed) then exit 1;
  if Sys.getenv_opt "SHOW" <> None then List.iter (fun (file, name, body) ->
      let text = match body with Resolved.Compute e | Each { item = e; _ } | Fold { step = e; _ } | Search { test = e; _ } -> Model.expression ~checked:false e | _ -> "" in
      print_endline (file ^ " " ^ name ^ "  " ^ text)) !missed
