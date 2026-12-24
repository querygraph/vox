(* Two laws that help with a count of a list, so that no author has to write them:

   [f (a @ []) = f a] and [f (a @ x :: b) = f (x :: a @ b)].

   They say that an element counts the same wherever it is. With them, induction proves for example
   that [length (List.rev l) = length l]. They aren't true for every function, so each one has to
   have a proof before a property can use it. [List.rev_append], or an author's own function that puts two lists
   together, can take the place of [@]. *)
open Program

let list_of = function Data ("list", [ item ]) -> Some item | _ -> None

(* The argument that [g] takes apart, if it makes one list from two. *)
let joins (g : func) =
  match g.inputs with
  | [ a; b ] when g.recursive && a = b && g.output = a && list_of a <> None ->
    Option.map (fun (w : Joins.walk) -> w.subject) (Joins.walk g)
  | _ -> None

(* The laws about [f], which gets its list at [place], and [g], as properties next to [p]. *)
let about (p : func) (f : func) place (g : func) subject =
  let span = p.span and list = g.output in
  let item = Option.get (list_of list) in
  let make ty term = { term; ty; span } in
  let nil = make list (Make ({ family = "list"; tag = "[]" }, [])) in
  let cons x rest = make list (Make ({ family = "list"; tag = "::" }, [ x; rest ])) in
  let others = List.filteri (fun i _ -> i <> place) f.inputs in
  let count = List.length others in
  let slot i ty = make ty (Var i) in
  let measure l = make int (Call (f.name, List.mapi (fun i ty -> if i = place then l else slot (if i < place then i else i - 1) ty) f.inputs)) in
  let join a b = make list (Call (g.name, if subject = 0 then [ a; b ] else [ b; a ])) in
  let law suffix more left right =
    let inputs = others @ more in
    let param i ty = { shape = Bind { slot = i; name = Printf.sprintf "x%d" i }; pattern_type = ty; pattern_span = span } in
    let body = make bool (Primitive { name = "="; family = Some "int"; args = [ measure left; measure right ]; wraps = false }) in
    { p with name = String.concat "_" [ f.name; g.name; suffix ]; uid = String.concat "." [ f.uid; g.uid; suffix ]; recursive = false;
      arity = f.arity; inputs; output = bool; params = List.mapi param inputs; body = Expression body; labels = None; optional = List.map (fun _ -> None) inputs;
      check = Some (None, span); law = None; rules = []; public = false; inside = Some p.name; generic = None; reach = Private; gate = None; sites = [] } in
  let a = slot count list in
  let x = slot (count + 1) item and b = slot (count + 2) list in
  [ law "empty" [ list ] (join a nil) a; law "moved" [ list; item; list ] (join a (cons x b)) (cons x (join a b)) ]

(* The program with those of the laws that [holds] accepts, each in front of the first property that may need it. *)
let add ~holds declarations =
  let all = functions declarations in
  let counts (f : func) =
    let lists = List.filter (fun i -> list_of (List.nth f.inputs i) <> None) (List.mapi (fun i _ -> i) f.inputs) in
    if f.recursive && f.output = int && rule Requires f = None then List.map (fun place -> f, place) lists else [] in
  let known = ref [] in
  let wanted (p : func) =
    if p.check = None then []
    else begin
      let used = Samples.reach all [ p.name ] in
      let pair (f, place) g =
        match joins g with
        | Some subject when f.arity <= 1 && f.arity = g.arity && List.nth f.inputs place = g.output && not (List.mem (f.name, place, g.name) !known) ->
          known := (f.name, place, g.name) :: !known;
          about p f place g subject
        | _ -> [] in
      List.concat_map (fun count -> List.concat_map (pair count) used) (List.concat_map counts used)
    end in
  let place keep = function
    | Function_def p as d -> List.map (fun law -> Function_def law) (keep p) @ [ d ]
    | d -> [ d ] in
  let laws = List.map (fun (p : func) -> p.name, wanted p) all in
  let with_ keep = List.concat_map (place (fun p -> List.filter keep (Option.value (List.assoc_opt p.name laws) ~default:[]))) declarations in
  if List.for_all (fun (_, laws) -> laws = []) laws then None
  else
    let everything = with_ (fun _ -> true) in
    match List.filter (fun (law : func) -> holds everything law.name) (List.concat_map snd laws) with
    | [] -> None
    | true_ -> Some (with_ (fun law -> List.memq law true_))
