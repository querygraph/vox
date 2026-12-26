(* A property about plain data, next to integer arithmetic.

   One prover takes everything that is connected by a call. If a module counts the elements of
   [rev l] somewhere, then the prover for arithmetic gets [rev], and with it each property about
   [rev]. The other prover knows more about [rev (a @ b)]. So such a property can have copies of the
   functions that it needs, which nothing else calls. They are the same functions, under other names. *)
open Program

(* The functions that [f] calls, and those that they call. *)
let below functions (f : func) =
  let rec add found name =
    if List.mem name found then found
    else match List.find_opt (fun (g : func) -> g.name = name) functions with
      | Some g -> List.fold_left add (name :: found) (Groups.links g)
      | None -> found in
  List.filter (( <> ) f.name) (List.fold_left add [] (Groups.links f))

let plain (f : func) = f.rules = [] && f.gate = None && f.labels = None && f.owner = None && f.law = None && not (Fragment.effects f)

(* Can this property be apart, and does it have a reason to? *)
let possible functions (p : func) =
  let mine = below functions p in
  let is_mine (f : func) = List.mem f.name mine in
  let group = Groups.connected ~links:Groups.links functions [ p.name ] in
  p.check <> None && plain p
  && List.for_all (fun f -> not (is_mine f) || plain f) functions
  && List.exists (fun (f : func) -> is_mine f && f.recursive) functions
  && List.exists (fun (f : func) -> List.mem f.name group && Fragment.effects f) functions

(* The program in which the properties with these [names] have copies of what they need. The function
   that [=] on a list stands for is one of them. *)
let declarations ~file ~names all =
  let all = Equality.prepare ~file all in
  let functions = functions all in
  let apart = List.filter (fun (f : func) -> List.mem f.name names) functions in
  let needed = List.concat_map (below functions) apart in
  let copied name = name ^ Text.inner_dot ^ "apart" in
  let func name = if List.mem name needed then copied name else name in
  let one = function
    | Function_def f when List.mem f.name names -> [ Function_def (Rename.func { Rename.nothing with func } f) ]
    | Function_def f when List.mem f.name needed ->
      let copy = Rename.func { Rename.nothing with func } f in
      [ Function_def f;
        Function_def { copy with public = false; inside = Some (Option.value f.inside ~default:f.name); generic = Some f.name; reach = Private; sites = [] } ]
    | d -> [ d ] in
  List.concat_map one all
