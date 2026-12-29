(* Use a proved property to prove another one.

   A property says that a function always returns true. So call it with the values at hand, and read
   its definition: every way through it that returns false is impossible. This also covers a
   condition, since the test of [if sorted l then ... else true] is looked up like any other call.

   A property that is proved by induction can use itself for a smaller argument. *)
open Program
open Prove

(* The body of a function that isn't recursive, for these arguments. A variable of its own means
   nothing to the caller. *)
let inlined (callee : Resolved.definition) types args body =
  let known = List.combine (List.map Resolved.slot callee.func.params) args in
  let rec go (e : Resolved.expr) =
    match e.node with
    | Var slot -> Option.value (List.assoc_opt (Some slot) known) ~default:{ e with node = Var (-1) }
    | _ -> Resolved.map go e in
  go (Resolved.instantiate types body)

(* The calls of recursive functions in a property. Their arguments say which values it is about.
   With [through], those behind a function that isn't recursive count too, as in [over 5 items]
   where [over] calls [hits]. *)
let rec within ~through (e : Resolved.expr) =
  (match e.node with
   | Call { callee; _ } when callee.func.recursive -> [ e ]
   | Call { callee = { body = Compute body; _ } as callee; args; types; library = None; _ } when through ->
     within ~through (inlined callee types args body)
   | _ -> [])
  @ List.concat_map (within ~through) (Resolved.children e)

(* The same with the names inside of it replaced by what they stand for. *)
let rec written_out known (e : Resolved.expr) =
  match e.node with
  | Var slot -> Option.value (List.assoc_opt slot known) ~default:e
  | Bind (Some slot, value, body) -> written_out ((slot, written_out known value) :: known) body
  | _ -> Resolved.map (written_out known) e

let is_law (d : Resolved.definition) = not (top d.func)
let calls (d : Resolved.definition) = List.concat_map (within ~through:(not (is_law d))) (Resolved.parts d.body)

(* The reads in a law that Vox wrote. They say which positions it is about. *)
let rec reads (e : Resolved.expr) =
  (match e.node with Read _ -> [ e ] | _ -> []) @ List.concat_map reads (Resolved.children e)

(* A law that Vox wrote is an equation, and says what its left side is. It only helps where all the
   calls of that side occur. In its own proof by induction it may help elsewhere too, which is
   [loose] below. *)
let left (d : Resolved.definition) =
  let within e = within ~through:false e @ reads e in
  let rec first (e : Resolved.expr) =
    match e.node, Resolved.children e with
    (* An equation between tests is a choice too. *)
    | Choose (left, _, _), _ when (match e.source.term with Primitive { name = "="; _ } -> true | _ -> false) -> within left
    | Choose (_, yes, _), _ -> first yes
    | _, left :: _ -> within left
    | _, [] -> [] in
  match d.func.inside, d.body with
  | Some _, Compute e -> first e
  | _ -> []

(* Can a proof use this property? One without a recursive function says nothing new. *)
let usable (d : Resolved.definition) =
  let f = d.func in
  f.check <> None && not f.recursive && d.given = [] && d.context = [] && rule Requires f = None
  && (match d.body with Compute _ -> true | _ -> false) && calls d <> []

(* What two shapes say together about one value, unless they exclude each other. *)
let rec meet (a : Resolved.shape) (b : Resolved.shape) : Resolved.shape option =
  match a.made, b.made with
  | None, made | made, None -> Some { slot = None; made }
  | Some (tag, xs), Some (other, ys) when tag = other ->
    let parts = List.map2 meet xs ys in
    if List.mem None parts then None else Some { slot = None; made = Some (tag, List.map Option.get parts) }
  | _ -> None

let rec written (e : Resolved.expr) : Resolved.shape =
  match e.node with Make (tag, parts) -> { slot = None; made = Some (tag, List.map written parts) } | _ -> { slot = None; made = None }

(* The cases of a function for these arguments of a call, as cases of the variables among them. The
   same variable can be there twice, as in [merge l l], and [merge l []] has fewer cases. *)
let cases_for ~place (structure : Resolved.structure) args =
  let variable (e : Resolved.expr) = match e.node with Var slot -> place slot | _ -> None in
  let args = List.map (List.nth args) structure.places in
  let places = List.fold_left (fun all e -> match variable e with Some i when not (List.mem i all) -> all @ [ i ] | _ -> all) [] args in
  let case (shapes, body) =
    let fits = List.for_all2 (fun shape e -> meet shape (written e) <> None) shapes args in
    let about i = List.filter_map (fun (shape, e) -> if variable e = Some i then Some shape else None) (List.combine shapes args) in
    let join shapes = List.fold_left (fun all shape -> Option.bind all (meet shape)) (Some (Resolved.part None)) shapes in
    let found = List.map (fun i -> join (about i)) places in
    if fits && not (List.mem None found) then Some (List.map Option.get found, body) else None in
  let add all (shapes, body) = if List.mem_assoc shapes all then all else all @ [ shapes, body ] in
  let cases = List.fold_left add [] (List.filter_map case structure.cases) in
  if places = [] || List.exists (fun (shapes, _) -> List.for_all (fun (s : Resolved.shape) -> s.made = None) shapes) cases then None
  else Some { Resolved.places; cases }

(* The arguments on which a property can be proved by induction: those that go to a recursive
   function are split like they are there. If they go to several, the one with the most cases counts.
   Two values can be compared by induction on either. Last come the cases of two functions together,
   as [zip a b] and [zip b a] need. *)
let structures (d : Resolved.definition) =
  let place slot = List.find_index (fun p -> Resolved.slot p = Some slot) d.func.params in
  let structure (e : Resolved.expr) =
    match e.node with
    | Call { callee = { structure = Some structure; _ } as callee; args; _ } ->
      List.filter_map (cases_for ~place structure) (args :: if Equality.own callee.func then [ List.rev args ] else [])
    | _ -> [] in
  let add found (s : Resolved.structure) =
    let same, others = List.partition (fun (other : Resolved.structure) -> other.places = s.places) found in
    match same with
    | [ other ] when List.compare_lengths other.cases s.cases >= 0 -> found
    | _ -> others @ [ s ] in
  let found = List.fold_left add [] (List.concat_map structure (calls d)) in
  let together (a : Resolved.structure) (b : Resolved.structure) =
    let places = a.places @ List.filter (fun i -> not (List.mem i a.places)) b.places in
    let about (s : Resolved.structure) shapes i = Option.value (List.assoc_opt i (List.combine s.places shapes)) ~default:(Resolved.part None) in
    let case (xs, body) (ys, _) =
      let shapes = List.map (fun i -> meet (about a xs i) (about b ys i)) places in
      if List.mem None shapes then None else Some (List.map Option.get shapes, body) in
    let cases = List.concat_map (fun x -> List.filter_map (case x) b.cases) a.cases in
    if a == b || List.length places > 2 || List.compare_lengths cases a.cases <= 0 then None else Some { Resolved.places; cases } in
  found @ List.concat_map (fun a -> List.filter_map (together a) found) found

(* A property about a function that counts its steps can be proved for smaller arguments first: what
   gets smaller in the calls of the function gets smaller here. *)
let sized t (d : Resolved.definition) =
  let place (arg : Resolved.expr) = match arg.node with
    | Var slot -> List.find_index (fun p -> Resolved.slot p = Some slot) d.func.params
    | _ -> None in
  let reason (e : Resolved.expr) = match e.node with
    | Call { callee; args; library = None; _ } when Grown.possible callee ->
      let places = List.map place args in
      let use (by, _) = if List.for_all (fun i -> List.nth places i <> None) (Ending.places by) then Some (Ending.move (fun i -> Option.get (List.nth places i)) by) else None in
      Option.bind (List.assoc_opt callee.func.name t.counted) use
    | _ -> None in
  List.sort_uniq compare (List.filter_map reason (calls d))

(* The same with one more level: each part of the argument's own type has a case for every
   constructor too. A rule about neighbors needs to see two of them. *)
let deeper layouts inputs (structure : Resolved.structure) =
  let own ty (shape : Resolved.shape) =
    match shape.made with
    | None -> [ shape ]
    | Some (tag, parts) ->
      let types = List.assoc tag (Option.get (Layouts.constructors layouts ty)) in
      let split (part : Resolved.shape) part_ty =
        if part.made <> None || part_ty <> ty then [ part ]
        else
          let case (tag, types) = { part with made = Some (tag, List.map (fun _ -> { Resolved.slot = None; made = None }) types) } in
          List.map case (Option.get (Layouts.constructors layouts ty)) in
      let all = List.fold_right2 (fun part ty rest -> List.concat_map (fun one -> List.map (List.cons one) rest) (split part ty)) parts types [ [] ] in
      List.map (fun parts -> { shape with made = Some (tag, parts) }) all in
  let types = List.map (List.nth inputs) structure.places in
  let every shapes = List.fold_right2 (fun ty shape rest -> List.concat_map (fun one -> List.map (List.cons one) rest) (own ty shape)) types shapes [ [] ] in
  { structure with cases = List.concat_map (fun (shapes, body) -> List.map (fun shapes -> shapes, body) (every shapes)) structure.cases }

(* The parts of an argument that has a case of its own. A proof can use itself for them. *)
let smaller layouts ty value =
  let rec parts part (value : Path.value) =
    match value with
    | Made (tag, values) ->
      let types = List.assoc tag (Option.get (Layouts.constructors layouts part)) in
      List.concat (List.map2 (fun part value -> (if part = ty then [ value ] else []) @ parts part value) types values)
    | _ -> [] in
  parts ty value

(* How many values one search below may compare. Calls inside calls multiply the ways to choose.
   None of the recorded proofs needs 200 of these steps. *)
let most_steps = 20_000

(* How many ways to keep at a time, of those that cover the most calls. *)
let most_ways = 300

(* How well a property fits the calls here. A [settled] one only has calls that were made already. *)
type fit = { closeness : int; settled : bool }

(* The ways to choose the inputs of a property so that its calls are among those on this path. The
   number says how close it is to what is here: how many of the calls are among them, less those
   that would be new. *)
let instances t (d : Resolved.definition) ~loose (path : Path.t) =
  let same ty a b = spell t ty a = spell t ty b in
  let types = List.combine (List.map Resolved.slot d.func.params) d.func.inputs in
  (* What the names inside of the property stand for. *)
  let rec binds (e : Resolved.expr) =
    (match e.node with Bind (Some slot, value, _) -> [ slot, value ] | _ -> []) @ List.concat_map binds (Resolved.children e) in
  let bound = List.concat_map binds (Resolved.parts d.body) in
  let steps = ref 0 in
  (* The values that one is equal to. The path stays the same here, so each is only looked up once. *)
  let equations = lazy (equations t path) and found = Hashtbl.create 16 in
  let others ty text =
    match Hashtbl.find_opt found (ty, text) with
    | Some others -> others
    | None ->
      let others = equals ~known:(Lazy.force equations) ty text in
      Hashtbl.add found (ty, text) others;
      others in
  let alike ty a b = same ty a b || (let text = spell t ty b in List.exists (fun (other, _, _) -> other = text) (others ty (spell t ty a))) in
  (* The constructor of a value, which can also be known because the value is equal to another one. *)
  let made ty text =
    match List.assoc_opt text path.tags with
    | Some (tag, values, _) -> Some (tag, values)
    | None -> List.find_map (function _, Path.Made (tag, values), _ -> Some (tag, values) | _ -> None) (others ty text) in
  let rec fit (e : Resolved.expr) value known =
    incr steps;
    match e.node with
    | _ when !steps > most_steps -> []
    | Var slot when List.mem_assoc (Some slot) types ->
      (match List.assoc_opt slot known with
       | None -> [ (slot, value) :: known ]
       | Some other ->
         let ty = List.assoc (Some slot) types in
         if alike ty other value then [ known ] else [])
    | Call { callee; _ } when callee.func.recursive ->
      List.filter_map (fun (found, known) -> if alike callee.func.output found.Path.value value then Some known else None) (answers e known)
    | Make (tag, parts) ->
      (match value with
       | Made (other, values) -> if other = tag then all parts values known else []
       | Unknown { ty; text; _ } ->
         (match made ty text with
          | Some (other, values) when other = tag -> all parts values known
          | _ -> [])
       | _ -> [ known ])
    (* A string that is made of others. *)
    | Join (_, a, b) ->
      (match value with Buffer { made = Joined (x, y); _ } -> all [ a; b ] [ Buffer x; Buffer y ] known | _ -> [])
    | Slice (a, from, size) ->
      (match value with Buffer { made = Part (x, place); size = Some long; _ } -> all [ a; from; size ] [ Buffer x; Int place; Int long ] known | _ -> [])
    (* A string or an array that a loop makes. *)
    | Call { callee; args; types; _ } when makes callee.func ->
      (match value with
       | Buffer { made = Looped { loop; types = others; inputs; _ }; _ } when loop = callee.func.name && others = types -> all args inputs known
       | _ -> [])
    | Call { callee = { body = Compute body; _ } as callee; args; types; library = None; _ } when Fragment.array callee.func.output && not callee.func.recursive ->
      let parameters = List.map (fun p -> Option.value (Resolved.slot p) ~default:(-1)) callee.func.params in
      fit (written_out (List.combine parameters args) (Resolved.instantiate types body)) value known
    | Var slot when List.mem_assoc slot bound -> fit (List.assoc slot bound) value known
    | Bind (_, _, body) -> fit body value known
    | Choose (_, yes, { node = Unreachable _; _ }) -> fit yes value known
    (* Any other expression may have this value. The proof finds out. *)
    | _ -> [ known ]
  and all parts values known = List.fold_left2 (fun all part value -> List.concat_map (fit part value) all) [ known ] parts values
  and answers e known =
    match e.node with
    | Call { callee; args; types; _ } ->
      let from ((call : Path.call), (answer : Path.answer)) =
        if call.promise.unit_name <> "" || call.promise.promised <> callee.func.name || call.types <> types then []
        else
          List.map (fun known -> answer, known) (all args answer.inputs known) in
      List.concat_map from path.answers
    | Read (array, index) ->
      let from (read : Path.read) =
        let place = Term.show read.index in
        let value = Path.Buffer read.buffer and index_value = Path.Int read.index in
        let answer = { Path.given = read.buffer.name ^ " " ^ place; value = Option.value read.content ~default:(Path.Opaque ""); inputs = [ value; index_value ]; origin = [] } in
        List.map (fun known -> answer, known) (all [ array; index ] [ value; index_value ] known) in
      List.concat_map from path.reads
    | _ -> [] in
  (* A call says what the property is about only if its arguments are known. In
     [let a, b = split l in length a + length b], any call of [length] could be one of these two. *)
  let rec exact (e : Resolved.expr) =
    match e.node with
    | Var slot when List.mem_assoc slot bound -> exact (List.assoc slot bound)
    | Var slot -> List.mem_assoc (Some slot) types
    | Bind (_, _, body) | Choose (_, body, { node = Unreachable _; _ }) -> exact body
    | Join (_, a, b) -> exact a && exact b
    | Slice (a, from, size) -> exact a && exact from && exact size
    | Call { callee; args; _ } -> (callee.func.recursive || makes callee.func) && List.for_all exact args
    | Read (array, index) -> exact array && exact index
    | Make (_, parts) -> List.for_all exact parts
    | _ -> false in
  let needed = if loose then [] else left d in
  (* One that covers many calls says more about them. *)
  let best all = List.stable_sort (fun (a, _) (b, _) -> List.compare_lengths b a) all in
  let extend all e =
    let exact = exact e in
    let more (matched, known) =
      List.map (fun ((answer : Path.answer), known) -> (if (not exact) || List.mem answer.given matched then matched else answer.given :: matched), known) (answers e known) in
    let all = List.concat_map (fun one -> if List.memq e needed then more one else more one @ [ one ]) all in
    if List.compare_length_with all most_ways <= 0 then all else List.filteri (fun i _ -> i < most_ways) (best all) in
  let calls = calls d @ if is_law d then List.concat_map reads (Resolved.parts d.body) else [] in
  let certain = List.length (List.filter exact calls) in
  best (List.fold_left extend [ [], [] ] calls)
  |> List.map (fun (matched, known) -> { closeness = (2 * List.length matched) - certain; settled = certain > 0 && List.length matched = certain }, known)

(* Does this path tell already that the property is true for these arguments? Then it says nothing new. *)
let known_already t (d : Resolved.definition) args (path : Path.t) =
  let given = List.combine (List.map Resolved.slot d.func.params) args in
  let rec value (e : Resolved.expr) : Path.value option =
    match e.node with
    | Var slot -> List.assoc_opt (Some slot) given
    | Make (tag, parts) ->
      let parts = List.map value parts in
      if List.mem None parts then None else Some (Made (tag, List.map Option.get parts))
    | _ -> None in
  let rec truth (e : Resolved.expr) =
    match e.node with
    | Boolean b -> Some b
    | Choose (test, yes, no) ->
      (match truth test with
       | Some b -> truth (if b then yes else no)
       | None -> (match truth yes with Some b when truth no = Some b -> Some b | _ -> None))
    | Call { callee; args; types; _ } when callee.func.recursive ->
      let same (ty, arg) other = match value arg with Some v -> spell t ty v = spell t ty other | None -> false in
      let made ((call : Path.call), (answer : Path.answer)) =
        call.promise.unit_name = "" && call.promise.promised = callee.func.name && call.types = types
        && List.for_all2 same (List.combine callee.func.inputs args) answer.inputs in
      Option.bind (List.find_opt made path.answers) (fun (_, (answer : Path.answer)) ->
        match answer.value with
        | Bit b -> Some b
        | Opaque bit -> Option.map fst (List.assoc_opt bit path.bits)
        | _ -> None)
    | _ -> None in
  match d.body with Compute body -> truth body = Some true | _ -> false

(* The arguments for a property, best ones first, and how close they are. [itself]
   has the places of the induction. The claim holds for a part of the first one, or for the same
   first one and a part of the next. *)
let arguments t s (d : Resolved.definition) ?itself ~loose path =
  let slots = List.map Resolved.slot d.func.params in
  let complete known =
    let argument i slot = match Option.bind slot (fun slot -> List.assoc_opt slot known), itself with
      | Some value, _ -> Some value
      | None, Some (Parts places) when not (List.mem i places) -> Some (List.nth s.arguments i)
      | None, Some Smaller when known <> [] -> Some (List.nth s.arguments i)
      | None, _ -> None in
    List.mapi argument slots in
  let choices (matched, known) =
    let values = complete known in
    List.map (fun values -> matched, values) @@
    match itself with
    | None | Some Smaller -> [ values ]
    | Some (Parts places) ->
      let put place value = List.mapi (fun i other -> if i = place then Some value else other) in
      let rec closer values = function
        | [] -> []
        | place :: rest ->
          let ty = List.nth d.func.inputs place and here = List.nth s.arguments place in
          let fits other = match List.nth values place with Some value -> spell t ty other = spell t ty value | None -> true in
          let same = List.mapi (fun i other -> if List.mem i rest && other = None then Some (List.nth s.arguments i) else other) values in
          List.map (fun value -> put place value same) (List.filter fits (smaller t.layouts ty here))
          @ if fits here then closer (put place here values) rest else [] in
      closer values places in
  let all = List.concat_map choices (instances t d ~loose path) in
  List.filter_map (fun (matched, values) -> if List.mem None values then None else Some (matched, List.map Option.get values)) all

(* How many properties one step of a proof may use, and how many laws that Vox wrote. These come to
   an end by themselves. *)
let most = 16
let most_laws = 16

(* The definition of a property can have tests of its own, which need a proof again. Only the
   properties before it can help with those, as they did for the property itself, so this ends. *)
let allowed t =
  match t.using with
  | None -> t.induction, t.lemmas
  | Some used ->
    let rec before = function
      | (d, _) :: _ when d == used -> []
      | lemma :: rest -> lemma :: before rest
      | [] -> [] in
    None, before t.lemmas

let use t s ~at d goal args path follow =
  let during using run =
    let outer = t.using in
    t.using <- using;
    Fun.protect ~finally:(fun () -> t.using <- outer) run in
  let outer = t.using in
  during (Some d) (fun () -> suppose t s ~at d goal args path (fun path -> during outer (fun () -> follow path)))

(* Something went wrong after a test, so it is not about the test, and no search for a proof of that may catch it. *)
exception Later of exn

(* Show that a test succeeds, with the help of the properties before this one. Each use makes new
   calls, which could be used forever, as in [l @ []] and then [(l @ []) @ []]. So what was possible
   before the last use comes first. [waiting] has that, in order. Of the new uses, one that is about
   more of the calls here comes first. Vox's own laws come before all others, because they make a
   value simpler. *)
let truth t s ~at reason value path accept =
  let induction, lemmas = allowed t in
  (* A law that Vox wrote is only for the functions in it, or in its rules. Its own proof only uses other laws, as
     when Vox found it. *)
  let functions = List.rev_map (fun (_, (d : Resolved.definition)) -> d.func) t.functions in
  let here = lazy (List.map (fun (f : func) -> f.name) (Samples.near ~lemmas:(t.opens <> Nothing) functions s.goal.func)) in
  let helps ((d : Resolved.definition), _) =
    let known (e : Resolved.expr) = match e.node with Call { callee; _ } -> List.mem callee.func.name (Lazy.force here) | _ -> true in
    if not (is_law d) then top s.goal.func || s.goal.func.check = None else List.for_all known (calls d) in
  let rec attempt accept used waiting path =
    truth t s ~missing:(fun () -> help accept used waiting path) ~at reason value path accept
  (* What equal values say about the calls that are here comes before any property, which can make new calls. *)
  and help accept used waiting path =
    match revisit t s ~look:false path (attempt accept used waiting) with
    | Some proof -> proof
    | None ->
    let candidate (d : Resolved.definition) ?itself ?(loose = false) goal =
      if d.func.arity > 0 && d.func.arity <> s.goal.func.arity then [] else
      let fresh_ (matched, args) =
        let key = d.func.name, List.map2 (spell t) d.func.inputs args in
        if List.mem_assoc key used then None else Some (matched, (key, (d, goal, args))) in
      List.filter_map fresh_ (arguments t s d ?itself ~loose path) in
    let own = match induction with
      | Some (d, itself, goal) -> candidate d ~itself goal
      | None -> [] in
    (* Only after all others, because it can go on for long without getting closer. *)
    let loose = match induction with
      | Some (d, itself, goal) when left d <> [] -> candidate d ~itself ~loose:true goal
      | _ -> [] in
    (* When no property is left, the definitions may say more about calls with a value whose constructor is known by now. *)
    let give_up () = match revisit t s ~look:true path (attempt accept used []) with
      | Some proof -> proof
      | None -> raise (Unproved (Explain.place at)) in
    let rec first = function
      | [] -> give_up ()
      | (_, (d, _, args)) :: rest when is_law d && known_already t d args path -> first rest
      | (key, (d, goal, args)) :: rest ->
        let cases = t.cases and reached = ref false in
        let follow path = reached := true; attempt accept ((key, is_law d) :: used) rest path in
        (* More facts can't hurt, so go back only if this property says nothing here. *)
        try use t s ~at d goal args path follow with
        | (Unproved _ | Unbounded _ | Certificate.Large _ | Issue.Found { code = "V302"; _ }) when not !reached ->
          t.cases <- cases;
          first rest in
    let laws, properties = List.partition snd used in
    if List.length properties >= most || List.length laws >= most_laws then give_up ()
    else
      let others = List.concat_map (fun (d, goal) -> candidate d goal) (List.filter helps lemmas) in
      let sorted = List.stable_sort (fun (a, _) (b, _) -> compare b.closeness a.closeness) in
      (* With cases on an argument, the property itself says most about the parts. *)
      let by_size = match induction with Some (_, Smaller, _) -> true | _ -> false in
      let found = List.map snd ((if by_size then sorted (own @ others) else own @ sorted others) @ loose) in
      (* A property without new calls can't be used forever, and neither can one that is proved for
         smaller arguments first. If they fit, they come before anything that was possible earlier. *)
      let first_of fits uses = List.filter_map (fun (fit, use) -> if fits fit then Some use else None) uses in
      let close =
        (if by_size then first_of (fun fit -> fit.closeness >= 0) own else []) @ first_of (fun fit -> fit.settled) (own @ others) in
      let add all (key, use) = if List.mem_assoc key all then all else (key, use) :: all in
      let laws, others = List.partition (fun (_, (d, _, _)) -> is_law d) (List.rev (List.fold_left add [] (close @ waiting @ found))) in
      first (laws @ others) in
  if lemmas = [] && induction = None then Prove.truth t s ~at reason value path accept
  else
    let cases = t.cases and quiet = t.quiet and patient = t.patient in
    let with_ ~quiet ~patient run =
      let before = t.quiet, t.patient in
      t.quiet <- quiet;
      t.patient <- patient;
      Fun.protect ~finally:(fun () -> t.quiet <- fst before; t.patient <- snd before) run in
    let missing () =
      let go_on proof = try with_ ~quiet ~patient (fun () -> accept proof) with e -> raise (Later e) in
      match with_ ~quiet:true ~patient:false (fun () -> help go_on [] [] path) with
      | proof -> proof
      | exception Later e -> raise e
      | exception (Unproved _ | Unbounded _ | Certificate.Large _ | Issue.Found { code = "V302"; _ }) ->
        t.cases <- cases;
        accept (fail t s ~at path reason) in
    Prove.truth t s ~missing ~at reason value path accept
