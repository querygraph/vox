(* The functions of other modules that Vox accepts, for one number and a list, an array or a string.
   compare_compiled.ml runs them. *)
let flag b = if b then 1 else 0

let numbers (x : int) (l : int list) =
  let one y =
    [ min x y; max x y; Int.min y x; Int.max y x; abs y; Int.abs x; succ x; Int.succ y; pred x; Int.pred y; compare x y; Int.compare y x;
      flag (Int.equal x y); x mod 3; y / 2 ] in
  List.concat_map one l

let bools (x : int) (l : int list) =
  let one y =
    let a = x > 0 and b = y > 0 in
    [ flag (Bool.equal a b); flag (Bool.not a); Bool.to_int b; flag (not b); flag (a && b); flag (a || b) ] in
  List.concat_map one l

(* Letters far from each other, and characters just outside of them. *)
let letter n =
  match n with
  | -1 -> 'a' | 0 -> 'z' | 1 -> 'A' | _ -> '['

let characters (x : int) (l : int list) =
  let one y =
    let a = letter x and b = letter y in
    [ Char.code a; Char.code (Char.chr (Char.code b)); Char.compare a b; compare a b; flag (Char.equal a b); flag (a < b); flag (a >= b);
      Char.code (Char.lowercase_ascii b); Char.code (Char.uppercase_ascii b) ] in
  List.concat_map one l

(* Every character that a letter's case could be wrong for. *)
let cases (x : int) (_ : int list) =
  let rec go n = if n <= 0 then [] else Char.code (Char.lowercase_ascii (Char.chr n)) :: Char.code (Char.uppercase_ascii (Char.chr n)) :: go (n - 1) in
  if x = 0 then go 140 else []

let pairs (x : int) (l : int list) =
  let one y = let p = (x, y) in [ fst p; snd p; Fun.id y ] in
  List.concat_map one l

let adapted (x : int) (l : int list) =
  let below (a : int) (b : int) = a < b in
  let from (a : int) (b : int) = if a > b then 5 else b in
  List.filter (Fun.negate (fun y -> y > x)) l @ List.map (Fun.flip from x) l @ List.map (Fun.const x) l
  @ [ Fun.flip from x 1; Fun.const x 7; flag (Fun.negate (below x) 0); flag (Fun.negate Bool.not (x > 0)) ]

let options (x : int) (l : int list) =
  let first = match l with [] -> None | y :: _ -> Some y in
  let half n = if n > 0 then Some 7 else None in
  let number = function None -> -9 | Some n -> n in
  [ flag (Option.is_some first); flag (Option.is_none first); Option.value first ~default:x; number (Option.map (fun y -> min x y) first);
    number (Option.bind first half); Option.fold ~none:x ~some:(fun y -> max x y) first; number (Option.some x);
    Option.compare Int.compare first (if x < 0 then None else Some x);
    (match Option.to_result ~none:x first with Ok n -> n | Error _ -> -8); List.length (Option.to_list first) ]

let results (x : int) (l : int list) =
  let first = match l with [] -> Error x | y :: _ -> Ok y in
  let half n = if n > 0 then Ok 7 else Error 5 in
  let number = function Ok n -> n | Error n -> if n = 5 then 6 else -9 in
  [ flag (Result.is_ok first); flag (Result.is_error first); Result.value first ~default:x; number (Result.map (fun y -> min x y) first);
    number (Result.bind first half); number (Result.map_error (fun _ -> 5) first); number (Result.ok x); number (Result.error x);
    Result.fold ~ok:(fun y -> max x y) ~error:(fun e -> e) first; (match Result.to_option first with None -> -8 | Some n -> n) ]

let get (_ : int) (l : int list) =
  let first = match l with [] -> None | y :: _ -> Some y in
  [ Option.get first ]

let head (x : int) (l : int list) = List.cons x [ List.hd l ]
let tail (_ : int) (l : int list) = List.tl l

(* A walk along an array or a string is a function's whole body. Only a loop that makes one can be inside of it. *)
let array_length (_ : int) (a : int iarray) = Iarray.length a
let array_get (x : int) (a : int iarray) = Iarray.get a x
let array_fold (x : int) (a : int iarray) = Iarray.fold_left (fun known y -> if y > known then y else known) x a
let array_exists (x : int) (a : int iarray) = Iarray.exists (fun y -> y > x) a
let array_for_all (x : int) (a : int iarray) = Iarray.for_all (fun y -> y > x) a
let array_find_opt (x : int) (a : int iarray) = Iarray.find_opt (fun y -> y > x) a
let array_find_index (x : int) (a : int iarray) = Iarray.find_index (fun y -> y > x) a

let array_map (x : int) (a : int iarray) = Iarray.map (fun y -> if y > x then x - y else 7) a
let array_mapi (x : int) (a : int iarray) = Iarray.mapi (fun i y -> if i = 1 then x else i + y) a
let array_init (x : int) (a : int iarray) = Iarray.init (Iarray.length a) (fun i -> if i = 0 then x else Iarray.get a (i - 1))

let array_twice (x : int) (a : int iarray) =
  let b = Iarray.map (fun y -> y - Iarray.length (Iarray.mapi (fun i z -> i + z) a)) (Iarray.mapi (fun i y -> if i = 1 then x else i + y) a) in
  let at i = if i < Iarray.length b then Iarray.get b i else 9 in
  [ Iarray.length b; at 0; at 1; at 2 ]

(* These searches and folds are inside of other expressions. *)
let array_searched (x : int) (a : int iarray) =
  let place = match Iarray.find_index (fun y -> y > x) a with Some i -> i | None -> -1 in
  let item = match Iarray.find_opt (fun y -> y > x) (Iarray.map (fun y -> y + 1) a) with Some y -> y | None -> -9 in
  [ flag (not (Iarray.exists (fun y -> y > x) a)); flag (Iarray.for_all (fun y -> y > x) a && x > 0); place; item;
    1 + Iarray.fold_left (fun known y -> if y > known then y else 2 * known) x a ]

let text_length (_ : int) (s : string) = String.length s
let text_get (x : int) (s : string) = Char.code (String.get s x)
let text_fold (x : int) (s : string) = String.fold_left (fun known c -> if c = 'a' then 0 else known) x s
let text_exists (x : int) (s : string) = String.exists (fun c -> c = letter x) s
let text_for_all (x : int) (s : string) = String.for_all (fun c -> c = letter x) s
let text_equal (_ : int) (s : string) = String.equal s "az"
let text_empty (_ : int) (s : string) = s = ""
let text_joined (x : int) (s : string) =
  let t = s ^ "az" in
  let u = String.cat (letter x |> fun c -> if c = 'a' then "[" else "") (t ^ s) in
  let at (s : string) i = if 0 <= i && i < String.length s then Char.code s.[i] else -1 in
  [ String.length t; String.length u; String.length t + String.length u; at t 0; at t (x + 1); at t (String.length s); at t 3; at t 4;
    at u 0; at u 1; at u 2; at u 3; at u (String.length t + x); at u (String.length u - 1);
    flag (s ^ "" = s); flag ("" ^ s = s); flag (s ^ "a" = "a" ^ s); flag (t = "aaz") ]
let text_past (x : int) (s : string) = Char.code (s ^ "a").[String.length s + x]

let text_sub (x : int) (s : string) = Char.code (String.sub (s ^ "az") (x + 1) 2).[0]
let text_rest (x : int) (s : string) = Char.code (String.sub s x (String.length s - x)).[0]
let text_map (x : int) (s : string) = String.map (fun c -> if c = letter x then 'z' else Char.uppercase_ascii c) s
let text_mapi (x : int) (s : string) = String.mapi (fun i c -> if i = x then c else '-') s
let text_twice (x : int) (s : string) =
  let t = String.mapi (fun i c -> if i = x then c else '-') (String.map (fun c -> if c = letter x then 'z' else Char.uppercase_ascii c) s) in
  let at i = if i < String.length t then Char.code t.[i] else 0 in
  [ String.length t; at 0; at 1; at 2 ]
let text_nested (x : int) (s : string) =
  let t = String.map (fun c -> if c = letter x then 'z' else c) s in
  [ String.length (String.map Char.uppercase_ascii t); flag (t = s); flag (String.map Char.uppercase_ascii s = s);
    flag (x > 0 && String.starts_with ~prefix:"z" (String.map (fun c -> if c = letter x then 'z' else c) (s ^ "a"))) ]
let text_searched (x : int) (s : string) =
  let loud = String.map Char.uppercase_ascii s in
  [ flag (String.exists (fun c -> c = letter x) (s ^ "a")); flag (String.for_all (fun c -> c <> letter x) loud);
    x + String.fold_left (fun known c -> if c = 'a' then known + 1 else known) 0 s ]
let text_made (x : int) (s : string) =
  let t = String.make (String.length s) (letter x) in
  let at i = if i < String.length t then Char.code t.[i] else 0 in
  [ String.length t; at 0; at 1; at 2; at 3 ]
let text_letter (x : int) (s : string) =
  let at c = match String.index_opt (s ^ "z") c with Some i -> i | None -> -1 in
  [ flag (String.contains s (letter x)); flag (String.contains (String.map Char.uppercase_ascii s) 'A'); at 'a'; at 'q'; at (letter x);
    String.length (String.make (String.length s) 'b'); flag (String.make (String.length s) 'a' = s); flag (not (String.contains s 'a') && x > 0) ]
let text_init (_ : int) (s : string) = String.init (String.length s) (fun i -> String.get s (String.length s - 1 - i))
let text_letters (x : int) (a : int iarray) = String.init (Iarray.length a) (fun i -> if Iarray.get a i > x then '+' else '-')
let text_concat (x : int) (s : string) =
  let all = String.concat (String.sub s 0 (min 1 (String.length s))) (List.take (x + 1) [ s; "b"; ""; s ]) in
  let at n = if n < String.length all then Char.code all.[n] else 0 - 1 in
  [ String.length all; at 0; at 1; at 2; at 3; at 4; at 5; at 6; at 7 ]
let text_sides (x : int) (s : string) =
  [ flag (String.starts_with ~prefix:"a" s); flag (String.starts_with ~prefix:"" s); flag (String.starts_with ~prefix:"az" s);
    flag (String.ends_with ~suffix:"a" s); flag (String.ends_with ~suffix:"" s); flag (String.ends_with ~suffix:"za" s);
    flag (String.starts_with ~prefix:s "aza"); flag (String.ends_with ~suffix:s "zaz"); flag (String.starts_with ~prefix:s (s ^ "a"));
    flag (String.ends_with ~suffix:s (s ^ "a")); x ]
