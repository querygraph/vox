(* Functions that the reader takes out of another one, because they call themselves. *)
open Frontend
open Pure_context

(* Call a lifted function, with what it needs from here. *)
let call_inner ctx loc ty { fn; outside } args =
  let held (id,ty) =
    let slot = Option.get (variable ctx ty (Path.Pident id)) in
    node loc (Data.read ~callback:true ctx.types loc ty) "var" ["slot",`Int slot] in
  node loc ty "call" ["name",`String fn.name; "args",`List (List.map held outside @ args); "uid",`String fn.uid]

let noted notes source name = List.find_map (fun (e,n,x) -> if e == source && n = name then Some x else None) notes

(* The variable that a function made from [source] adds under this name. *)
let own ctx source name =
  match noted ctx.lifted.own source name with
  | Some id -> id
  | None ->
      let id = Frontend.variable name in
      ctx.lifted.own <- (source,name,id) :: ctx.lifted.own;
      id

(* [make] a function from [source] and give the type of its answer, unless there is one that knows
   the same. [also] has what matters to it next to the facts here. *)
let once ctx source ?(also=[]) make =
  let known = also @ List.map (fun f -> f.key) ctx.facts in
  match List.find_opt (fun (e,other,_) -> e == source && other = known) ctx.lifted.made with
  | Some (_,_,made) -> made
  | None ->
      let made = make () in
      ctx.lifted.made <- (source,known,made) :: ctx.lifted.made;
      made

(* {1 Rules of a lifted function} *)

let holds id ids = List.exists (fun (other,_) -> Ident.same id other) ids
let join ids more = ids @ List.filter (fun (id,_) -> not (holds id ids)) more

(* The facts about variables from [outside], and all the variables that they need. *)
let rec relevant facts outside =
  let about = List.filter (fun f -> List.exists (fun (id,_) -> holds id outside) f.about) facts in
  let all = List.fold_left (fun ids f -> join ids f.about) outside about in
  if List.compare_lengths all outside = 0 then about,all else relevant facts all

(* Ask whether these values obey the rule with this name. *)
let obeys ctx loc name ?(what="the inputs") args =
  let fn = match List.find_opt (fun fn -> fn.name = name) ctx.functions with
    | Some fn -> fn
    | None -> fail loc "define %s before the function with this rule" name in
  if List.length args <> fn.arity then
    fail loc "expected %d arguments to %s, %s" (List.length args) name what;
  node loc Pure_expr.bool_type "call" ["name",`String name; "args",`List args; "uid",`String fn.uid]

(* A rule that the source names, about these variables. *)
let named loc (name,at) about =
  let ids = List.map fst about in
  let holds ctx var = obeys ctx loc name ~what:"the inputs and then what changes in the loop" (List.map var ids) in
  {key=name; about; at=Some at; holds}

(* What a function is told next to the facts around it. [params] are its variables after those from
   outside, and [answer] stands for its result. *)
type given = { params : Ident.t list; before : context fact list; answer : Ident.t option; after : context fact list }

let nothing = { params=[]; before=[]; answer=None; after=[] }

(* All of these facts, about variables with these types. *)
let conjunction ctx loc ids inputs facts =
  let slots = List.mapi (fun i id -> id,i) ids in
  let var id =
    let i = snd (List.find (fun (other,_) -> Ident.same id other) slots) in
    node loc (List.nth inputs i) "var" ["slot",`Int i] in
  let inside = {ctx with slots; next_slot=List.length inputs; enclosing=None} in
  let both a b = node loc Pure_expr.bool_type "primitive" ["name",`String "&&"; "args",`List [a;b]] in
  match List.map (fun f -> f.holds inside var) facts with
  | first :: rest -> List.fold_left both first rest
  | [] -> invalid_arg "Lifted.conjunction"

(* The same as a function of its own. *)
let predicate ctx loc ~code ~suffix ids inputs facts =
  let body = conjunction ctx loc ids inputs facts in
  let text key = match List.assoc key code with `String s -> s | _ -> invalid_arg "Lifted.predicate" in
  let name = text "name" ^ "_" ^ suffix in
  let at = Option.value (List.find_map (fun f -> f.at) facts) ~default:(span loc) in
  let param i ty = node loc ty "bind" ["slot",`Int i; "name",`String (Printf.sprintf "x%d" i)] in
  `Assoc ["name",`String name; "span",at],
  `Assoc ["kind",`String "function"; "name",`String name; "uid",`String (text "uid" ^ "." ^ suffix);
          "span",span loc; "recursive",`Bool false; "inside",`String (root ctx); "arity",List.assoc "arity" code; "inputs",`List inputs;
          "output",Pure_expr.bool_type; "params",`List (List.mapi param inputs); "check",`Null; "body",body]

(* Make a function of its own. [define] reads its parameters and its body in a new context. The
   first reading finds what it uses from outside, after what always comes [first], and the second
   one can pass that on. Every call has to prove what the function takes for granted: its rules, and
   the facts around it about what it uses. A [total] function is a predicate that is true where these
   facts don't hold, so that it can be used anywhere. *)
let lift ?(first=[]) ?(kind="List") ?(total=false) ?(given=nothing) ctx loc ~source ~label ~id ?uid ~arity define =
  let { codes; known; taken; made; _ } = ctx.lifted and wraps = !(ctx.wraps) in
  let rec unused name = if List.mem name taken then unused (name ^ "_") else name in
  let plain = ctx.owner ^ "_" ^ label in
  let name = unused plain in
  let uid = match uid with
    | Some uid when name = plain -> uid
    | Some uid -> uid ^ "." ^ name
    | None -> kind ^ "." ^ name in
  let rec attempt outside =
    ctx.lifted.codes <- codes;
    ctx.lifted.made <- made;
    ctx.lifted.taken <- name :: taken;
    ctx.wraps := wraps;
    let i = {fn={id; uid; name; arity; order=None}; outside} in
    ctx.lifted.known <- i :: known;
    let types = Data.scope ~providers:ctx.providers ctx.types.families in
    let inside = {ctx with types; slots=[]; next_slot=0; tests=None; cell=None; copies=0; captured=[]; owner=name; enclosing=Some ctx; rules=None; cells=[]; constants=[]; final=[]} in
    let hold (id,ty) =
      let read = Data.parameter types loc ty in
      node loc read "bind" ["slot",`Int (capture inside id ty); "name",`String (Ident.name id)],read in
    let held,kinds = List.split (List.map hold outside) in
    let patterns,inputs,output,code = define inside i in
    let facts,all = relevant ctx.facts (List.rev_map (fun (id,_,ty) -> id,ty) inside.captured) in
    if List.compare_lengths all outside <> 0 then attempt all
    else begin
      let inputs = kinds @ inputs and held_ids = List.map fst outside in
      let facts,code =
        if facts = [] || not total then facts,code
        else begin
          let test = conjunction {ctx with types} loc held_ids inputs facts in
          let truth = node loc output "construct" ["family",`String "bool"; "name",`String "true"; "args",`List []] in
          [],["body",node loc output "if" ["args",`List [test;List.assoc "body" code;truth]]]
        end in
      let code = ["kind",`String "function"; "name",`String name; "uid",`String uid; "span",span loc;
                  "recursive",`Bool true; "inside",`String (root ctx); "arity",`Int (Data.arity types);
                  "inputs",`List inputs; "output",output; "params",`List (held @ patterns); "check",`Null] @ code in
      let rule key suffix ids inputs facts =
        if facts = [] then [],[]
        else let name,made = predicate {ctx with types} loc ~code ~suffix ids inputs facts in [key,name],[made] in
      let variables = held_ids @ given.params in
      let requires,first = rule "requires" "before" variables inputs (facts @ given.before) in
      let ensures,second = match given.answer with
        | Some id -> rule "ensures" "after" (variables @ [id]) (inputs @ [output]) given.after
        | None -> [],[] in
      ctx.lifted.codes <- `Assoc (code @ requires @ ensures) :: second @ first @ ctx.lifted.codes;
      i
    end in
  let outside = Option.value (noted ctx.lifted.outsides source label) ~default:first in
  let i = attempt outside in
  if i.outside != outside then ctx.lifted.outsides <- (source,label,i.outside) :: ctx.lifted.outsides;
  i

(* One loop has the invariant. It can be read more than once. *)
let claim loc v =
  match v.used with
  | Some other when other <> loc -> fail loc "a function with an invariant has one loop"
  | _ -> v.used <- Some loc
