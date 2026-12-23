(* Print a module of random functions from an integer and a list to an integer. Each one ends soon,
   but it may raise an exception or go past the limits of an integer. *)

let programs = 150

type scope = {
  ints : string list; lists : string list;  (* Variables that can be read here. *)
  refs : string list; heads : string list;  (* References to integers and to lists. *)
  owned : bool;  (* This function can assign them. *)
}

let count = ref 0
let fresh prefix = incr count; Printf.sprintf "%s%d" prefix !count
let pick l = List.nth l (Random.int (List.length l))
let text = Printf.sprintf

let rec integer d s =
  let sub () = integer (d - 1) s in
  if d <= 0 then pick ([ string_of_int (Random.int 9); text "(-%d)" (1 + Random.int 5) ] @ s.ints @ List.map (( ^ ) "!") s.refs)
  else match Random.int 24 with
    | 0 | 1 -> text "(%s + %s)" (sub ()) (sub ())
    | 2 -> text "(%s - %s)" (sub ()) (sub ())
    | 3 -> text "(%s * %s)" (sub ()) (sub ())
    | 4 -> text "(%s %s %d)" (sub ()) (pick [ "/"; "mod" ]) (pick [ 1; 2; 3; 7; -1; -2; -5 ])
    | 5 -> text "(%s %s %s)" (sub ()) (pick [ "/"; "mod" ]) (sub ())
    | 6 -> text "(%s %s)" (sub ()) (pick [ "land 3"; "land 7"; "asr 1"; "asr 4"; "lsl 2" ])
    | 7 | 8 -> text "(if %s then %s else %s)" (boolean (d - 1) s) (sub ()) (sub ())
    | 9 ->
      let v = fresh "v" in
      text "(let %s = %s in %s)" v (sub ()) (integer (d - 1) { s with ints = v :: s.ints })
    | 10 ->
      let a = fresh "a" and b = fresh "b" in
      let inner = { s with ints = a :: b :: s.ints } in
      text "(let %s, %s = (%s, %s) in %s)" a b (sub ()) (sub ()) (integer (d - 1) inner)
    | 11 ->
      let h = fresh "h" and t = fresh "t" in
      text "(match %s with [] -> %s | %s :: %s -> %s)" (several (d - 1) s) (sub ()) h t
        (integer (d - 1) { s with ints = h :: s.ints; lists = t :: s.lists })
    | 12 ->
      let a = fresh "a" and y = fresh "y" in
      text "(List.fold_left (fun %s %s -> %s) %s %s)" a y (integer (d - 1) { s with ints = a :: y :: s.ints; owned = false }) (sub ()) (several (d - 1) s)
    | 13 -> text "(match List.find_opt (fun y -> %s) %s with Some z -> z | None -> %s)" (boolean (d - 1) { s with ints = "y" :: s.ints; owned = false }) (several (d - 1) s) (sub ())
    | 14 -> text "(%s %s %s)" (pick [ "min"; "max"; "compare" ]) (text "(%s : int)" (sub ())) (sub ())
    | 15 -> text "(if %s then %s else %s)" (boolean (d - 1) s) (sub ()) (pick [ "failwith \"stop\""; "raise Not_found"; "invalid_arg \"stop\"" ])
    | 16 ->
      let go = fresh "go" and i = fresh "i" and a = fresh "a" in
      let inner = { s with ints = i :: a :: s.ints; owned = false } in
      text "(let rec %s (%s : int) (%s : int) = if %s <= 0 then %s else %s (%s - 1) %s in %s (%s land 3) %s)" go i a i (integer (d - 1) inner) go i
        (integer (d - 1) inner) go (sub ()) (sub ())
    | 17 ->
      let f = fresh "f" and y = fresh "y" in
      let body = integer (d - 1) { s with ints = y :: s.ints; owned = false } in
      text "(let %s (%s : int) = %s in %s %s + %s (%s))" f y body f (pick [ "2"; "(-1)" ]) f (sub ())
    | 18 | 19 ->
      (* Two or three functions that need each other. The last one also calls the first twice, and
         sometimes all of them call themselves. *)
      let all = Random.bool () in
      let names = List.init (2 + Random.int 2) (fun _ -> fresh "m") in
      let i = fresh "i" and a = fresh "a" in
      let inner = { s with ints = i :: a :: s.ints; owned = false } in
      let step name = text "%s (%s - 1) %s" name i (integer (d - 1) inner) in
      let define j name =
        let next = if j + 1 < List.length names then step (List.nth names (j + 1)) else text "%s + %s" (step (List.hd names)) (step (List.hd names)) in
        let next = if all then text "(if %s then %s else %s)" (boolean (d - 1) inner) (step name) next else next in
        text "%s (%s : int) (%s : int) = if %s <= 0 then %s else %s" name i a i (integer (d - 1) inner) next in
      text "(let rec %s in %s (%s land 7) %s)" (String.concat " and " (List.mapi define names)) (pick names) (sub ()) (sub ())
    | _ -> block d s

(* A value that needs statements. It can only assign the references that it makes. *)
and block d s =
  let r = fresh "r" and q = fresh "q" in
  let inner = { ints = s.ints; lists = s.lists; refs = [ r ]; heads = [ q ]; owned = true } in
  let visible = { inner with refs = r :: s.refs; heads = q :: s.heads } in
  let steps = String.concat "; " (List.init (1 + Random.int 3) (fun _ -> statement (d - 1) inner visible)) in
  text "(let %s = ref %s in let %s = ref %s in %s; %s)" r (integer (d - 1) s) q (several (d - 1) s) steps (integer (d - 1) { visible with owned = false })

(* [own] has the references to assign, and [s] everything to read. *)
and statement d own s =
  let step s = statement (d - 1) own s in
  match if d <= 0 then Random.int 4 else Random.int 13 with
  | 0 | 1 -> text "%s := %s" (pick own.refs) (integer (d - 1) s)
  | 2 -> text "%s %s" (pick [ "incr"; "decr" ]) (pick own.refs)
  | 3 -> text "%s := %s" (pick own.heads) (several (d - 1) s)
  | 4 -> text "(if %s then %s)" (boolean (d - 1) s) (step s)
  | 5 -> text "(if %s then (%s; %s) else %s)" (boolean (d - 1) s) (step s) (step s) (step s)
  | 6 | 7 ->
    let i = fresh "i" and first = Random.int 3 in
    let low = integer (d - 1) s in
    let inner = { s with ints = i :: s.ints } in
    let from = fresh "from" in
    if Random.bool () then text "(let %s = %s land 7 in for %s = %s to %s + %d do %s done)" from low i from from first (step inner)
    else text "(for %s = %d downto %s land 3 do %s; %s done)" i (first + 2) low (step inner) (step inner)
  | 8 ->
    let c = fresh "c" in
    text "(let %s = ref (%s land 3) in while !%s > 0 && %s do decr %s; %s done)" c (integer (d - 1) s) c (boolean (d - 1) s) c (step { s with refs = c :: s.refs })
  | 9 ->
    let y = fresh "y" in
    text "List.iter (fun %s -> %s) %s" y (step { s with ints = y :: s.ints }) (several (d - 1) s)
  | 10 ->
    let h = fresh "h" and t = fresh "t" in
    text "(match %s with [] -> %s | %s :: %s -> %s)" (several (d - 1) s) (step s) h t (step { s with ints = h :: s.ints; lists = t :: s.lists })
  | 11 -> text "(if %s then %s)" (boolean (d - 1) s) (pick [ "failwith \"stop\""; "raise Exit"; "()" ])
  | _ ->
    let v = fresh "v" in
    text "(let %s = %s in %s)" v (integer (d - 1) s) (step { s with ints = v :: s.ints })

and boolean d s =
  if d <= 0 then pick [ "true"; "false"; text "%s > %d" (pick ("x" :: s.ints)) (Random.int 3) ] |> text "(%s)"
  else match Random.int 7 with
    | 0 -> text "(%s && %s)" (boolean (d - 1) s) (boolean (d - 1) s)
    | 1 -> text "(%s || not %s)" (boolean (d - 1) s) (boolean (d - 1) s)
    | 2 -> text "List.%s (fun y -> %s) %s" (pick [ "exists"; "for_all" ]) (boolean (d - 1) { s with ints = "y" :: s.ints; owned = false }) (several (d - 1) s) |> text "(%s)"
    | 3 -> text "(List.mem %s %s)" (integer (d - 1) s) (several (d - 1) s)
    | _ -> text "(%s %s %s)" (integer (d - 1) s) (pick [ "="; "<>"; "<"; "<="; ">"; ">=" ]) (integer (d - 1) s)

and several d s =
  let sub () = several (d - 1) s in
  let inner = { s with ints = "y" :: s.ints; owned = false } in
  if d <= 0 then pick ([ "([] : int list)"; "l" ] @ s.lists @ List.map (( ^ ) "!") s.heads)
  else match Random.int 9 with
    | 0 -> text "(%s :: %s)" (integer (d - 1) s) (sub ())
    | 1 -> text "(List.map (fun y -> %s) %s)" (integer (d - 1) inner) (sub ())
    | 2 -> text "(List.filter (fun y -> %s) %s)" (boolean (d - 1) inner) (sub ())
    | 3 -> text "(List.rev %s)" (sub ())
    | 4 -> text "(%s @ %s)" (sub ()) (sub ())
    | 5 -> text "(if %s then %s else %s)" (boolean (d - 1) s) (sub ()) (sub ())
    | 6 -> text "(List.mapi (fun i y -> %s) %s)" (integer (d - 1) { inner with ints = "i" :: inner.ints }) (sub ())
    | 7 -> text "(List.filter_map (fun y -> if %s then Some %s else None) %s)" (boolean (d - 1) inner) (integer (d - 1) inner) (sub ())
    | _ -> pick ([ "l" ] @ s.lists @ List.map (( ^ ) "!") s.heads)

(* With [table], a list of the functions instead of their text. *)
let () =
  let seed = int_of_string Sys.argv.(1) and table = Array.length Sys.argv > 2 in
  Random.init seed;
  let start = { ints = [ "x" ]; lists = [ "l" ]; refs = []; heads = []; owned = true } in
  if table then Printf.printf "let all = [ %s ]\n" (String.concat "; " (List.init programs (fun i -> text "\"f%d\", Programs.f%d" i i)))
  else
    for i = 0 to programs - 1 do
      let body = if i mod 3 = 0 then integer 4 start else block (3 + i mod 2) start in
      Printf.printf "let f%d (x : int) (l : int list) : int =\n  %s\n" i body
    done
