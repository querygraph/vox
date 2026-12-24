(* Functions that carry something along a list, as in [go (x :: acc) rest] or [go (found || p x) rest]. *)
open Program

let slot (f : func) i = match List.nth_opt f.params i with Some { shape = Bind { slot; _ }; _ } -> slot | _ -> -1
let mentions slots e = List.exists (fun e -> match e.term with Var slot -> List.mem slot slots | _ -> false) (within e)

(* One for each way through the function. *)
type 'a ways = Last of 'a | Either of 'a ways * 'a ways

let rec map f = function Last a -> Last (f a) | Either (a, b) -> let a = map f a in Either (a, map f b)
let rec all = function Last a -> [ a ] | Either (a, b) -> all a @ all b

(* What such a function passes on at [place] when it calls itself. That is the last thing that it
   does, with the rest of the list and the same other arguments. *)
let passed (f : func) (w : Joins.walk) place =
  let free e = not (mentions [ w.rest ] e || List.exists (fun e -> match e.term with Call (name, _) -> name = f.name | _ -> false) (within e)) in
  let both a b = match a, b with Some a, Some b -> Some (Either (a, b)) | _ -> None in
  (* The variables in [carried] depend on what is carried along. A test of them could end early, or
     go another way, so there is none. *)
  let rec ends carried (e : expr) =
    match e.term with
    | Call (name, args) when name = f.name ->
      let same i arg = i = place || arg.term = Var (if i = w.subject then w.rest else slot f i) in
      let value = List.nth args place in
      if List.for_all Fun.id (List.mapi same args) && free value then Some (Last value) else None
    | If (test, a, b) when free test && not (mentions carried test) -> both (ends carried a) (ends carried b)
    | Let ({ shape = Bind { slot; _ }; _ } as p, value, body) when free value ->
      let carried = if mentions carried value then slot :: carried else carried in
      Option.map (map (fun last -> { last with term = Let (p, value, last) })) (ends carried body)
    | _ -> None in
  ends [ slot f place ] w.step
