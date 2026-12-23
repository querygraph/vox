(* Run Parallel.chunks and Parallel.range next to the compiled functions. The proof covers every
   input, but it says nothing about how the reader or the compiler could be wrong. *)
module J = Yojson.Safe.Util
open Vox_system
open Vox_translate.Arithmetic

let file = Unit.parallel.source

type t = { chunks : term; range : term; maximum : Z.t; limit : Z.t }
and term = Vox_translate.Arithmetic.t

let program report =
  let maximum = Z.pred (Z.shift_left Z.one (J.to_int (J.member "intBits" report) - 1)) in
  let limit = Z.of_int (J.to_int (J.member "arrayLimit" report)) in
  if Z.sign limit <= 0 || Z.gt limit maximum then failwith "unexpected array limit";
  let chunks, range = functions report in
  { chunks; range; maximum; limit }

(* {1 Running} *)

(* The operation, and why it isn't the mathematical one. *)
exception Outside of term * string

type value = Number of Z.t | Truth of bool | Numbers of Z.t * Z.t

let symbol op = fst (List.find (fun (_, (known, _)) -> known = op) operators)

(* Every number in between has to be one that the machine can hold, and none may be negative. *)
let rec run p env (term : term) =
  let number t = match run p env t with Number n -> n | _ -> assert false in
  let truth t = match run p env t with Truth b -> b | _ -> assert false in
  let checked ?(from = "") n =
    if Z.sign n < 0 || Z.gt n p.maximum then raise (Outside (term, Printf.sprintf "%s is %s, outside 0 to %s" from (Z.to_string n) (Z.to_string p.maximum)));
    Number n in
  match term.it with
  | Literal n -> checked n
  | Variable i -> checked (List.nth env i)
  | Limit -> checked p.limit
  | Either (a, b) -> Truth (truth a || truth b)
  | Branch (test, yes, no) -> Number (number (if truth test then yes else no))
  | Guard (test, body) -> if truth test then raise (Outside (test, "the function refuses valid inputs")) else run p env body
  | Bind (bound, body) -> run p (number bound :: env) body
  | Pair (a, b) -> let a = number a in Numbers (a, number b)
  | Binary (op, a, b) ->
    let a = number a in
    let b = number b in
    let shown = Printf.sprintf "%s %s %s" (Z.to_string a) (symbol op) (Z.to_string b) in
    match op with
    | Add -> checked ~from:shown (Z.add a b)
    | Sub -> checked ~from:shown (Z.sub a b)
    | Mul -> checked ~from:shown (Z.mul a b)
    | Div -> if Z.sign b = 0 then raise (Outside (term, "division by zero")) else checked ~from:shown (Z.div a b)
    | Minimum -> Number (Z.min a b)
    | Lt -> Truth (Z.lt a b)
    | Gt -> Truth (Z.gt a b)
    | Eq -> Truth (Z.equal a b)

(* {1 Comparing} *)

type call = Chunks of Z.t * Z.t | Range of Z.t * Z.t * Z.t  (* The grain, the length, and which chunk. *)

let specified = function
  | Chunks (g, n) -> Number (Z.cdiv n g)
  | Range (g, n, k) -> Numbers (Z.mul k g, Z.min n (Z.mul (Z.succ k) g))

let calls p =
  let z = Z.of_int in
  let upto a b = List.init (b - a + 1) (fun i -> z (a + i)) in
  let lengths = upto 0 64 @ [ z 4096; z 4097; Z.pred p.limit; p.limit ] and grains = upto 1 32 @ [ z 255; p.limit; Z.pred p.maximum; p.maximum ] in
  let at n g =
    let count = Z.cdiv n g in
    let chosen = if Z.leq count (z 64) then upto 0 (Z.to_int count - 1) else [ Z.zero; Z.div count (z 2); Z.pred count ] in
    Chunks (g, n) :: List.map (fun k -> Range (g, n, k)) chosen in
  List.concat_map (fun n -> List.concat_map (at n) grains) lengths

let arguments = function Chunks (g, n) -> [ g; n ] | Range (g, n, k) -> [ g; n; k ]
let body p = function Chunks _ -> p.chunks | Range _ -> p.range
let run_call p call = run p (arguments call) (body p call)

let compiled probe calls =
  let number n = `Intlit (Z.to_string n) in
  let input = Yojson.Safe.to_string (`List (List.map (fun c -> `List (List.map number (arguments c))) calls)) in
  let answer = function
    | `List [ `Int a; `Int b ] -> Numbers (Z.of_int a, Z.of_int b)
    | `Int n -> Number (Z.of_int n)
    | _ -> failwith "unexpected answer of the probe" in
  match Process.run ~input [ probe; "--calls" ] with
  | { status = Exited 0; out; _ } -> List.map answer (J.to_list (Yojson.Safe.from_string out))
  | { err; _ } -> failwith ("the probe failed. " ^ err)

let show = function
  | Number n -> Z.to_string n
  | Numbers (a, b) -> Printf.sprintf "%s, %s" (Z.to_string a) (Z.to_string b)
  | Truth b -> string_of_bool b

(* The first call with a wrong answer or an operation out of range. The small ones come first. *)
let problem p =
  let z = Z.of_int in
  let wrong call =
    let shown =
      String.concat ", " (List.map2 (fun name n -> name ^ "=" ^ Z.to_string n) (match call with Chunks _ -> [ "grain"; "n" ] | Range _ -> [ "grain"; "n"; "k" ]) (arguments call)) in
    let name = match call with Chunks _ -> "chunks" | Range _ -> "range" in
    match run_call p call with
    | value when value = specified call -> None
    | value ->
      let term = body p call in
      Some (call, Problem.at ~file ~code:"V102" term.place "Parallel.%s with %s gives %s. Expected %s." name shown (show value) (show (specified call)))
    | exception Outside (term, why) -> Some (call, Problem.at ~file ~code:"V101" term.place "Parallel.%s with %s: %s." name shown why) in
  List.find_map wrong ([ Chunks (p.maximum, z 2); Chunks (z 1, z 0); Range (z 4, z 9, z 2) ] @ calls p)

let compare_with p probe =
  let calls = calls p in
  let same call answer =
    if run_call p call <> specified call || answer <> specified call then
      failwith (Printf.sprintf "%s: compiled %s, specified %s" (String.concat " " (List.map Z.to_string (arguments call))) (show answer) (show (specified call))) in
  List.iter2 same calls (compiled probe calls);
  List.length calls

(* {1 Edits} *)

(* What the compiled function then answers, for the call where the problem must be found. *)
type edit = { name : string; change : string * string; call : t -> call; code : string; compiled : value }

let edits =
  let z = Z.of_int in
  [ { name = "overflow"; change = "1 + (n-1) / grain", "(n + grain - 1) / grain"; code = "V101"; call = (fun p -> Chunks (p.maximum, z 2)); compiled = Number (z (-1)) };
    { name = "underflow"; change = "if n = 0 then 0 else 1 +", "1 +"; code = "V101"; call = (fun _ -> Chunks (z 1, z 0)); compiled = Number (z 0) };
    { name = "tail"; change = "min grain (n - start)", "min grain (n - start) - 1"; code = "V102"; call = (fun _ -> Range (z 4, z 9, z 2)); compiled = Numbers (z 8, z 8) } ]

let follow report probe edit =
  let p = program report in
  match problem p with
  | Some (call, { code; _ }) when call = edit.call p && code = edit.code && compiled probe [ call ] = [ edit.compiled ] -> ()
  | Some (_, found) -> failwith (Printf.sprintf "%s: another problem than expected. %s" edit.name (Problem.show found))
  | None -> failwith (edit.name ^ ": no problem after the edit")
