(* Compare what the kernels say they proved with what Vox claims. The names alone prove nothing:
   a theorem can have the right name and say less, or need a premise that never holds. *)
open Program

type statements = (string * string) list

let arrow = "→"

(* Read a statement from left to right with the depth of its parentheses. Quoted names can
   contain any symbol. [visit] gets each position outside them, and the text at it. *)
let outside_names statement visit =
  let length = String.length statement in
  let rec go i quoted =
    if i < length then
      if statement.[i] = '"' then go (i + 1) (not quoted)
      else begin
        if not quoted then visit i statement.[i];
        go (i + 1) quoted
      end in
  go 0 false

(* The premises of a statement and what follows the last one. A claim that only occurs in a premise
   proves nothing. *)
let parts statement =
  let start = ref 0 and depth = ref 0 and premises = ref [] in
  let is_arrow i = i + String.length arrow <= String.length statement && String.sub statement i (String.length arrow) = arrow in
  let upto i = String.trim (String.sub statement !start (i - !start)) in
  outside_names statement (fun i symbol ->
    (match symbol with
     | '(' | '{' -> incr depth
     | ')' | '}' -> decr depth
     | _ ->
       if !depth = 0 && is_arrow i then begin
         premises := upto i :: !premises;
         start := i + String.length arrow
       end);
    if !depth < 0 then failwith "malformed AnTT statement");
  if !depth <> 0 then failwith "incomplete AnTT statement";
  List.rev !premises, upto (String.length statement)

let conclusion statement = snd (parts statement)

let fail format = Printf.ksprintf failwith format
let starts prefix text = String.starts_with ~prefix text
let ends suffix text = String.ends_with ~suffix text

let without prefix text =
  if starts prefix text then String.sub text (String.length prefix) (String.length text - String.length prefix) else text

(* The author proved exactly the goal that Vox generated. One more premise could make the whole
   theorem empty. *)
let goal ~namespace claim name statement =
  if statement <> Printf.sprintf "\"vox.%s.Goal_%s\"" namespace name then
    fail "%s must have exactly the generated type Code.Goal_%s" claim name

(* A theorem that Vox writes itself assumes what every call provides, in this order. After that it
   can only use the numbers of this machine. *)
let assumes ?(known = fun _ -> false) claim expected statement =
  let rec go expected found =
    match expected, found with
    | [], rest -> List.for_all known rest
    | e :: expected, f :: found -> e = f && go expected found
    | _ :: _, [] -> false in
  if not (go expected (fst (parts statement))) then fail "%s must assume only what every call provides" claim

let is_true = {| "std.Bool.true"|}

(* Claims about functions on plain data are equations. *)
let data ?(namespace = "Code") declarations targets (statements : statements) =
  let find name = List.find_opt (fun f -> f.name = name) (functions declarations) in
  let check (claim, name) =
    let statement = List.assoc claim statements in
    if starts "proof_" claim then goal ~namespace claim name statement
    else begin
      let body = conclusion statement in
      let mentions symbol = Text.contains (Printf.sprintf "\"vox.%s\"" symbol) body in
      let f = find name in
      let sites = match f with Some f -> f.sites | None -> [] and rules = match f with Some f -> f.rules | None -> [] in
      let admitted = namespace ^ ".admit₀" ^ name in
      let symbol =
        if starts "Code.calls_" claim then begin
          if sites = [] then fail "%s has no restricted calls" claim;
          admitted
        end
        else if String.contains name '.' then name else namespace ^ "." ^ name in
      if not (starts {|"std.Path.◌≡◌" |} body && mentions symbol) then
        fail "%s must conclude an equality mentioning the compiled %s" claim name;
      if starts "Code." claim then begin
        if starts "Code.contract_" claim && rules = [] then fail "missing result predicate for %s" name;
        if not (starts {|"std.Path.◌≡◌" {0} "std.Bool.Bool" |} body && ends is_true body) then
          fail "%s must prove the declared result predicate" claim;
        let includes (kind, r) =
          if not (mentions (namespace ^ "." ^ r.predicate)) then
            fail "%s must include %s %s" claim (List.assoc kind rule_kinds) r.predicate in
        List.iter includes rules;
        if sites <> [] && not (mentions admitted) then fail "%s must establish every call precondition" claim;
        Option.iter (fun f -> assumes claim (Statement.inputs ~namespace f) statement) f
      end
    end in
  List.iter check targets

(* The premises about the libraries' functions, which come before all others. *)
let opening promises =
  String.concat "" (List.map (fun part -> part ^ " " ^ arrow ^ " ") (Statement.promises promises))

(* A theorem assumes exactly the promises of this program, in order and each only once. *)
let promises claim context statement =
  (* Every type has values here, so a type parameter assumes nothing. *)
  let rec skip text =
    let parameter = Str.regexp "([^] \n\t()[]+ : Type 0) → " in
    if Str.string_match parameter text 0 then skip (Str.string_after text (Str.match_end ())) else text in
  let statement = skip statement and start = opening context in
  if not (starts start statement) then fail "%s must assume exactly the promises of the libraries it calls" claim;
  (* The rest can mention what a caller sees, such as a predicate. *)
  let rest = without start statement in
  if Text.contains ".Shape₀" rest || Text.contains ".Rule₀" rest then fail "%s assumes an additional promise" claim

(* Does the author's theorem about an array conclude the right law about this very function?
   Skip exactly one type argument, since the function can also occur in the property. *)
let concludes_law f body =
  let head = Statement.(code (law_name (law_of f))) ^ " " in
  starts head body
  && begin
    let tail = without head body in
    let depth = ref 0 and first = ref None in
    outside_names tail (fun i symbol ->
      match symbol with
      | '(' | '{' -> incr depth
      | ')' | '}' -> decr depth
      | ' ' when !depth = 0 && !first = None -> first := Some (i + 1)
      | _ -> ());
    match !first with
    | Some i -> starts (Printf.sprintf "(%s " (Statement.code f.name)) (Str.string_after tail i)
    | None -> false
  end

(* The theorems about the scheduler say what its reviewed statements say, in this namespace. *)
let reviewed = lazy Yojson.Safe.(
  let reviewed = Util.member "statements" (from_string (Library.file "contracts.lock")) in
  Util.(List.map (fun (name, s) -> name, to_string s) (to_assoc (member "antt" reviewed))))

let scheduler claims (statements : statements) =
  let check claim =
    let name = without "Code.Parallel." claim in
    let expected =
      Str.global_replace (Str.regexp_string "\"vox.") "\"vox.Code.Parallel." (List.assoc name (Lazy.force reviewed)) in
    if List.assoc_opt claim statements <> Some expected then fail "unreviewed scheduler statement %s" claim in
  List.iter check claims

type machine = {
  target : Target.t;
  records : data list;
  functions : (string * Resolved.definition) list;  (* In the order of the source. *)
  claims : string list;  (* About the scheduler. *)
  linked : bool;  (* The module uses libraries. *)
}

let machine t targets (statements : statements) =
  scheduler t.claims statements;
  let targets = List.filter (fun (claim, _) -> not (List.mem claim t.claims)) targets in
  (* The claims about a copy from a library are checked with that library. *)
  let own = List.filter (fun (_, (d : Resolved.definition)) -> d.func.owner = None) t.functions in
  let automatic = List.map (fun (name, (d : Resolved.definition)) -> "Code." ^ Model.claim d.func, name) own in
  let once (claim, name) =
    let d = List.assoc name t.functions in
    let lifted =
      match d.body with
      | Map { mapped; _ } when d.func.check <> None && List.mem_assoc ("proof_" ^ mapped.func.name) statements ->
        [ "lifted_" ^ name ]
      | _ -> [] in
    let choices = [ claim; "proof_" ^ name ] @ lifted in
    match List.filter (fun claim -> List.mem_assoc claim targets) choices with
    | [ found ] when List.assoc found targets = name -> ()
    | _ -> fail "expected exactly one proof of %s" claim in
  List.iter once automatic;
  let check (claim, name) =
    let statement = List.assoc claim statements in
    let body = conclusion statement in
    let d = List.assoc name t.functions in
    let written = starts "proof_" claim || starts "lifted_" claim in
    (* The goal of a handwritten proof is compared as a whole. *)
    if t.linked && not written then promises claim d.context statement;
    if List.mem_assoc claim automatic then begin
      if body <> Statement.expected ~records:t.records t.functions d then
        fail "incorrect checked predicate for %s" name;
      assumes ~known:(Statement.known t.target) claim (Statement.premises ~records:t.records d) statement
    end
    else if written then goal ~namespace:"Code" claim name statement
    else
      match d.body with
      | Each _ | Map _ ->
        if not (concludes_law d.func body) then
          fail "%s must conclude %s on the compiled %s" claim Statement.(law_name (law_of d.func)) name
      | _ ->
        if not (starts (Statement.code name ^ " ") body) then
          fail "%s must conclude a postcondition on the compiled %s" claim name in
  List.iter check targets

(* A library proved the rule that its callers assume. *)
let kept (library : Resolved.library) (name, claim) (statements : statements) =
  let d = List.assoc name library.definitions in
  let own = Promise.of_library library d in
  let types = Spelling.parameters d.func.arity in
  let subject = String.concat " " ((Statement.code (Model.run name) :: types) @ Promise.values d.given) in
  let subject = if types = [] then subject else Printf.sprintf "λ %s. %s" (String.concat " " types) subject in
  let subject = if types = [] && d.given = [] then subject else "(" ^ subject ^ ")" in
  let rule = Printf.sprintf "\"vox.Interface.%s.Rule₀%s\"" (Promise.interface library.library) name in
  if List.assoc claim statements <> opening d.context ^ String.concat " " ((rule :: Promise.values own.needs) @ [ subject ]) then
    fail "%s must prove the rule in the interface" claim
