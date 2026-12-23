(* The whole translation of a module on machine integers. *)
open Program

(* The numbers of the program and of the machine, for proofs that add constants. *)
let digits (target : Target.t) literals =
  let limits = List.map (fun (name, field) -> field, Target.value target name) Digits.limits in
  let values = List.sort_uniq Z.compare (literals @ List.map snd limits) in
  let magnitude n =
    let bits = Digits.spell ~zero:"zero" ~suc:"suc" ~twice:"twice" n in
    Printf.sprintf "abbrev pub magnitude%s : ℕ\nmagnitude%s = %s" (Z.to_string n) (Z.to_string n) bits in
  let define name value = Printf.sprintf "abbrev pub %s : ℤ\n%s = %s" name name value in
  let short n =
    let base = (Digits.literal n).base in
    let dot = String.index base '.' + 1 in
    String.sub base dot (String.length base - dot) in
  let number n =
    let atom = "pos magnitude" ^ Z.to_string (Z.abs n) in
    if Z.leq (Z.abs n) Z.one then None
    else Some (define (short n) (if Z.sign n > 0 then atom else Printf.sprintf "neg_ℤ (%s)" atom)) in
  let limit (field, n) = define field (if Z.equal n Z.one then "pos (suc zero)" else short n) in
  let radix = String.trim (Library.file "radix") in
  let base = String.concat radix (Str.split_delim (Str.regexp_string "@radix@") (Library.file "digits")) in
  let definitions =
    List.map magnitude (List.sort_uniq Z.compare (List.map Z.abs values))
    @ List.filter_map number values @ List.map limit limits in
  base ^ "\n" ^ String.concat "\n\n" definitions ^ "\n"

let describe f =
  let clause (kind, r) =
    let types = match r.types with None -> "" | Some ts -> " [" ^ String.concat ", " (List.map Interface.display ts) ^ "]" in
    Printf.sprintf "%s %s%s" (List.assoc kind rule_kinds) r.predicate types in
  "-- " ^ String.concat " " (f.name :: List.map clause f.rules)

let header = {|pub mod Machine
from std.Bool use Bool, false, true
from std.Int use ℤ, pos as pos₀, suc_ℤ, pred_ℤ
from std.Nat use zero as zero₀
from std.Path use ◌≡◌, refl|}

(* The parts of the library that a module uses, with the lines that import them. *)
let support (t : Resolve.t) definitions =
  let bodies = List.map (fun (d : Resolved.definition) -> d.body) definitions in
  let functions = List.map (fun (d : Resolved.definition) -> d.func) definitions in
  let uses test = List.exists (Resolved.exists (fun e -> test e.Resolved.node)) bodies in
  let ruled = List.filter (fun f -> f.rules <> []) functions in
  let contract = ruled <> [] || t.unwraps || uses (function Assert _ | Unreachable _ -> true | _ -> false) in
  let quotient = uses (function Divide _ -> true | _ -> false) in
  let optional t = Fragment.option (Fragment.element t) in
  let choice =
    List.exists (fun f -> List.exists optional f.inputs) functions
    || uses (function Optional _ | Match _ -> true | _ -> false) in
  let linear = List.exists (fun (d : Resolved.definition) -> d.linear) definitions in
  let product = linear && uses (function Scale _ -> true | _ -> false) in
  let part condition name lines =
    if not condition then None
    else Some (("pub mod " ^ name) :: lines, ("Code/" ^ name ^ ".antt", Library.file (String.lowercase_ascii name))) in
  let parts =
    [ part contract "Contract" (List.map describe ruled);
      part quotient "Quotient" [];
      part choice "Choice" [ "from std.Option use Option, none as none₀, some as some₀" ];
      part linear "Linear" [];
      (if linear then Some ([ "pub mod Digits" ], ("Code/Digits.antt", digits t.target t.literals)) else None);
      part product "Product" [];
      (if linear then Some ([ "from std.Nat use suc as suc₀" ], ("", "")) else None);
      part quotient "Checked" [] ] in
  let parts = List.filter_map Fun.id parts in
  let files = List.filter (fun (name, _) -> name <> "") (List.map snd parts) in
  String.concat "\n" (header :: List.concat_map fst parts), ("Code/Machine.antt", Library.file "machine") :: files

let traversal f = match f.body with Expression { term = Machine _; _ } -> true | _ -> false

let translate ~file ~cases ~laws ~required (report : Decode.report) declarations =
  let functions = functions declarations in
  let array_option f = match f.output with Data ("option", [ t ]) -> Fragment.array t | _ -> false in
  let later f = traversal f || array_option f || not (Fragment.scalar_function f) in
  if data_types declarations <> [] || List.exists later functions then raise Resolve.Later;
  let declarations = Interface.bind ~file ~machine:true declarations in
  let functions = Program.functions declarations in
  let t = Resolve.make ~file (Target.of_report report) in
  let reserved = List.filter (fun name -> name <> "some" && name <> "none") Names.reserved in
  let declare = Names.checker ~file ~taken:(reserved @ List.map Model.claim functions) in
  List.iter (fun f -> declare (Function_def f); Resolve.add t f) functions;
  let definitions = List.rev_map snd t.functions in
  let head, files = support t definitions in
  let generated = List.map (fun f -> "Code." ^ Model.claim f, f.name) functions in
  let law_file = Filename.remove_extension file ^ ".antt" in
  let targets = Laws.targets ~file:law_file ~generated ~required laws declarations in
  let prover = Prove.make ~file ~cases t.target t.functions in
  let automatic (d : Resolved.definition) = List.mem_assoc ("Code." ^ Model.claim d.func) targets in
  let proofs = List.map (Prove.theorem prover) (List.filter automatic definitions) in
  let goal (claim, name) =
    if not (String.starts_with ~prefix:"proof_" claim) then None
    else begin
      let d = List.assoc name t.functions in
      let goal = Goal.make t.target t.functions d.func in
      let fixed (limit, _) = List.mem_assoc limit goal.anchors in
      if d.linear then List.iter (fun (limit, _) -> ignore (Goal.limit goal limit)) (List.filter fixed Digits.limits);
      Some (Goal.manual goal)
    end in
  let code = String.concat "\n\n" (head :: List.map Model.func definitions) ^ "\n" in
  let proofs = String.concat "\n\n" (proofs @ List.filter_map goal targets) in
  ("Code.antt", code ^ "\n" ^ proofs ^ "\n") :: ("Lib.antt", Laws.main_module laws) :: files, targets
