(* Functions that the reader takes out of another one, because they call themselves. *)
open Frontend
open Pure_context

(* Call a lifted function, with what it needs from here. *)
let call_inner ctx loc ty { fn; outside } args =
  let held (id,ty) =
    let slot = Option.get (variable ctx ty (Path.Pident id)) in
    node loc (Data.read ~callback:true ctx.types loc ty) "var" ["slot",`Int slot] in
  node loc ty "call" ["name",`String fn.name; "args",`List (List.map held outside @ args); "uid",`String fn.uid]

(* Make a function of its own. [define] reads its parameters and its body in a new context. The
   first reading finds what it uses from outside, after what always comes [first], and the second
   one can pass that on. *)
let lift ?(first=[]) ?(kind="List") ctx loc ~label ~id ?uid ~arity define =
  let { codes; known; taken } = ctx.lifted and wraps = !(ctx.wraps) in
  let rec unused name = if List.mem name taken then unused (name ^ "_") else name in
  let name = unused (ctx.owner ^ "_" ^ label) in
  let uid = Option.value uid ~default:(kind ^ "." ^ name) in
  let attempt outside =
    ctx.lifted.codes <- codes;
    ctx.lifted.taken <- name :: taken;
    ctx.wraps := wraps;
    let i = {fn={id; uid; name; arity}; outside} in
    ctx.lifted.known <- i :: known;
    let types = Data.scope ~providers:ctx.providers ctx.types.families in
    let inside = {ctx with types; slots=[]; next_slot=0; tests=None; cell=None; copies=0; captured=[]; owner=name; enclosing=Some ctx; rules=None; cells=[]; constants=[]; final=[]} in
    let hold (id,ty) =
      let read = Data.parameter types loc ty in
      node loc read "bind" ["slot",`Int (capture inside id ty); "name",`String (Ident.name id)],read in
    let held,kinds = List.split (List.map hold outside) in
    let patterns,inputs,output,code = define inside i in
    let code = `Assoc (["kind",`String "function"; "name",`String name; "uid",`String uid; "span",span loc;
                        "recursive",`Bool true; "inside",`String (root ctx); "arity",`Int (Data.arity types);
                        "inputs",`List (kinds @ inputs); "output",output;
                        "params",`List (held @ patterns); "check",`Null] @ code) in
    ctx.lifted.codes <- code :: ctx.lifted.codes;
    i,List.rev_map (fun (id,_,ty) -> id,ty) inside.captured in
  fst (attempt (snd (attempt first)))

(* Give the function that was just lifted a part of the rules of the one around it. [before] and
   [after] are predicates about its own arguments, each with the positions that follow the inputs. The
   last position is the answer. Each of the [facts] compares
   integers that are arguments or constants. *)
type side = Argument of int | Constant of int

let promise ?(facts=[]) ctx loc v ~before ~after =
  match ctx.lifted.codes with
  | `Assoc code :: rest ->
      let get key = List.assoc key code in
      let items = function `List xs -> xs | _ -> [] and text = function `String s -> s | _ -> "" in
      let name = text (get "name") and inputs = items (get "inputs") and output = get "output" in
      let count = List.length v.givens in
      let known name = match List.find_opt (fun fn -> fn.name = name) ctx.functions with
        | Some fn -> fn
        | None -> fail loc "define %s before the function with this rule" name in
      let predicate suffix types facts tests =
        let slot i ty op extra = node loc ty op (("slot",`Int i) :: extra) in
        let holds ((name,_),extra) =
          let args = List.filteri (fun i _ -> i < count || List.mem i extra) (List.mapi (fun i ty -> slot i ty "var" []) types) in
          let fn = known name in
          if List.length args <> fn.arity then
            fail loc "expected %d arguments to %s, the inputs and then what changes in the loop" (List.length args) name;
          node loc Pure_expr.bool_type "call" ["name",`String name; "args",`List args; "uid",`String fn.uid] in
        let both a b = node loc Pure_expr.bool_type "primitive" ["name",`String "&&"; "args",`List [a;b]] in
        let compare_ (op,a,b) =
          let side = function
            | Argument i -> slot i Pure_expr.integer_type "var" []
            | Constant n -> Pure_expr.int loc "integer" ["value",`Int n] in
          node loc Pure_expr.bool_type "primitive" ["name",`String op; "family",`String "int"; "args",`List [side a;side b]] in
        let tests = List.map compare_ facts @ List.map holds tests in
        let body = List.fold_left both (List.hd tests) (List.tl tests) in
        `Assoc ["kind",`String "function"; "name",`String (name ^ "_" ^ suffix); "uid",`String (text (get "uid") ^ "." ^ suffix);
                "span",get "span"; "recursive",`Bool false; "inside",`String (root ctx); "arity",get "arity"; "inputs",`List types;
                "output",Pure_expr.bool_type;
                "params",`List (List.mapi (fun i ty -> slot i ty "bind" ["name",`String (Printf.sprintf "x%d" i)]) types);
                "check",`Null; "body",body] in
      let rule kind suffix types facts tests =
        if facts = [] && tests = [] then [],[]
        else
          let at = match tests with ((_,at),_) :: _ -> at | [] -> get "span" in
          [kind,`Assoc ["name",`String (name ^ "_" ^ suffix); "span",at]],[predicate suffix types facts tests] in
      let requires,first = rule "requires" "before" inputs facts before in
      let ensures,second = rule "ensures" "after" (inputs @ [output]) [] after in
      ctx.lifted.codes <- `Assoc (code @ requires @ ensures) :: second @ first @ rest
  | _ -> assert false

(* One loop has the invariant. It can be read more than once. *)
let claim loc v =
  match v.used with
  | Some other when other <> loc -> fail loc "a function with an invariant has one loop"
  | _ -> v.used <- Some loc

(* A fold keeps the accumulator, its last argument but one. *)
let keep_fold ctx loc v keeps =
  claim loc v;
  let inputs = match ctx.lifted.codes with
    | `Assoc code :: _ -> (match List.assoc "inputs" code with `List xs -> List.length xs | _ -> 0)
    | _ -> 0 in
  let accepts = List.map (fun rule -> rule,[]) (Option.to_list v.accepts) in
  promise ctx loc v ~before:((keeps,[inputs - 2]) :: accepts) ~after:[keeps,[inputs]]
