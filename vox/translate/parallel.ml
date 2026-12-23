(* The AnTT library for parallel calls, next to the proof about their scheduler. *)
open Program

let sites functions =
  let site f = Option.map (fun s -> (match traversal f with Some { operation = Fill _; _ } -> true | _ -> false), s) (schedule f) in
  List.filter_map site functions

let replace_first pattern text whole = Str.replace_first (Str.regexp_string pattern) text whole

(* A contract mentions these types, so a proof that the author writes has to see them. *)
let expose name source =
  let declaration = "\ndata " ^ name ^ " " in
  if Scheduler.occurrences declaration source <> 1 then failwith ("unexpected scheduler declaration " ^ name);
  replace_first declaration ("\npub data " ^ name ^ " ") source

(* Clauses for the worker pool are only there for a program that uses one. *)
let with_clauses ~keep whole =
  let start = "-- BEGIN POOLED\n" and stop = "-- END POOLED\n" in
  match Str.split_delim (Str.regexp_string start) whole with
  | before :: ([ _; _; _ ] as clauses) ->
    let clause text =
      match Str.bounded_split_delim (Str.regexp_string stop) text 2 with
      | [ clause; rest ] -> (if keep then clause else "") ^ rest
      | _ -> failwith "unfinished pooled scheduler clause" in
    before ^ String.concat "" (List.map clause clauses)
  | _ -> failwith "expected three pooled scheduler clauses"

let halves name =
  match Str.bounded_split_delim (Str.regexp_string "\n\n") (Library.file name) 2 with
  | [ imports; body ] -> imports, body
  | _ -> failwith ("unexpected library file " ^ name)

let library ~file ~report ~admissions ~mapped functions =
  let sites = sites functions in
  let use = Scheduler.use sites in
  let scheduler = Scheduler.source ~file ~report sites in
  let pooled = use <> Scheduler.Fresh in
  let types = [ "Phase"; "Trace"; "Outcome"; "Slot"; "FailureTree" ] @ if pooled then [ "Reports" ] else [] in
  let scheduler = List.fold_left (fun source name -> expose name source) scheduler types in
  let configured = List.exists (fun (_, s) -> supplied s <> []) sites in
  let sliced = List.exists (fun (ranges, s) -> ranges && supplied s <> []) sites in
  let header, body = halves "parallel" in
  let when_ condition parts = if condition then parts else [] in
  let slice_imports, slices = halves "slices" in
  let headers =
    [ header ] @ when_ admissions [ "use vox.Code.Guard"; "use vox.Code.Entry" ]
    @ when_ (use = Ranges) [ slice_imports ] @ when_ configured [ "from std.Int use negsuc" ] in
  let bodies =
    [ with_clauses ~keep:pooled body ] @ when_ admissions [ Library.file "admission" ]
    @ when_ (use = Ranges) [ slices ] @ when_ configured [ Library.file "settings" ]
    @ when_ (configured && admissions) [ Library.file "scheduled" ]
    @ when_ sliced [ Library.file "slice_settings" ] @ when_ mapped [ Library.file "mapping" ] in
  String.concat "\n" (headers @ [ scheduler ] @ bodies)

let imports = {|pub mod Checked
pub mod Parallel
from std.List use [], ◌∷◌
from std.Nat use suc as suc₀, suc-le-suc, zero-le, ℕ, ◌+◌

abbrev twice₀ : ℕ → ℕ
twice₀ x = x + x|}

let number = Digits.spell ~zero:"zero₀" ~suc:"suc₀" ~twice:"twice₀"

(* The successor in front shows that a setting is positive, without counting up to it. *)
let setting = function
  | Fixed n -> Printf.sprintf "(suc₀ %s)" (number (Z.pred n))
  | Given _ -> invalid_arg "Parallel.setting"
