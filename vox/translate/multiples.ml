(* What is known about products and quotients. The arithmetic search only adds. So each fact
   here is about sums of names, one of which stands for the product. *)

let ( let* ) = Option.bind
let one = Term.shift 1 Term.zero

(* If [x] is at most 15, then [4 * q <= 15] says that [q] is at most 3.75. It is an integer, so a
   proof by contradiction gives 3. *)
let rounded (t : Scope.t) x q factor =
  let limit upper =
    let* n = Limits.endpoint t.path.order t.goal.anchors x ~upper in
    let limit = Scope.number t (Z.div n factor) in
    let left, right = if upper then q, limit else limit, q in
    Option.map (fun proof -> { Order.left; right; proof }) (Scope.prove t left right) in
  Scope.learn t (List.filter_map limit [ false; true ])

(* Say that [q * factor + r = x], for a quotient by a constant. Name the multiples of [q] on the
   way to [q * factor]. They go from zero towards [x], and never pass it. A later multiplication
   finds them there. *)
let whole (t : Scope.t) ~above ~positive x y q r factor =
  let sign (z : Term.t) proof : Order.fact =
    let left, right = if above then Term.zero, z else z, Term.zero in
    { left; right; proof } in
  let known z = sign z (Option.get (Scope.prove t (sign z "").left (sign z "").right)) in
  let facts = ref [] and products = ref [] in
  let note (fact : Order.fact) =
    let named = { fact with proof = t.fresh () } in
    facts := named :: !facts;
    Scope.remember t fact named.proof;
    named in
  let side n (z, (away : Order.fact)) (a, (from : Order.fact)) =
    let sum = Scope.atom t in
    let plus = Term.combine Plus z a and same = Text.app "Machine.same" [ Term.show sum ] in
    Scope.define t sum plus;
    (* The sum is further from zero than [z]. *)
    let grows = note (
      if above then { left = z; right = sum; proof = Text.app "Quotient.more" [ Term.show z; from.proof ] }
      else { left = sum; right = z; proof = Text.app "Quotient.less" [ Term.show z; from.proof ] }) in
    let steps = if above then [ away.proof; grows.proof ] else [ grows.proof; away.proof ] in
    let beyond = note (sign sum (Option.get (Order.compose steps))) in
    facts := { left = plus; right = sum; proof = same } :: { left = sum; right = plus; proof = same } :: !facts;
    products := ((Term.show q, Z.to_string n), sum) :: !products;
    sum, beyond in
  let multiple = Resolved.multiple ~known:(fun _ -> None) ~plus:side factor (q, known q) in
  let total, _ = side Z.zero multiple (r, known r) in
  let exact = Product.proof (Term.show q) factor ~swapped:false in
  let split = Text.app "Quotient.split" (List.map Term.show [ x; y; fst multiple ] @ [ positive; exact ]) in
  List.iter (fun fact -> ignore (note fact)) (Scope.equal total x split);
  (* Learn everything at once. Each new set of facts costs a search. *)
  t.path <- Path.extend { t.path with products = !products @ t.path.products } (List.rev !facts)

(* Is it positive or zero, or else negative or zero? *)
let sign t x =
  match Scope.prove t Term.zero x with
  | Some proof -> Some (true, proof)
  | None -> Option.map (fun proof -> false, proof) (Scope.prove t x Term.zero)

(* One integer times a factor that others share: the integer, a name for the product, and a proof
   that this is the product. *)
type multiple = { times : Term.t; product : Term.t; exact : string }

let flip a b proof = Text.app "Product.flip" [ Term.show a; Term.show b; proof ]

let next w m =
  { times = Term.shift 1 m.times; product = Term.combine Plus m.product w;
    exact = Text.app "Times.next" [ Term.show m.times; Term.show w; m.exact ] }

(* The other products of [w]. *)
let others (t : Scope.t) w =
  let other ((a, b), product) =
    if Term.equal b w then Some { times = a; product; exact = "refl" }
    else if Term.equal a w then Some { times = b; product; exact = flip a b "refl" }
    else None in
  List.filter_map other t.path.areas

(* Equal integers have equal multiples, whatever the sign of [w]. *)
let alike t w a b =
  match Scope.prove t a.times b.times, Scope.prove t b.times a.times with
  | Some h, Some i ->
    Scope.equal a.product b.product (Text.app "Times.alike" [ Term.show w; h; i; a.exact; b.exact ])
  | _ -> []

(* Multiply both sides of [a <= b] by [w]. A negative factor turns it around. *)
let scale w (above, sign) a b proof : Order.fact =
  let proof = Text.app (if above then "Times.grow" else "Times.shrink") [ Term.show w; sign; proof; a.exact; b.exact ] in
  if above then { left = a.product; right = b.product; proof } else { left = b.product; right = a.product; proof }

let compare_ t w sign a b =
  let try_ a b = Option.to_list (Option.map (scale w sign a b) (Scope.prove t a.times b.times)) in
  match try_ (next w a) b with [] -> try_ a b | facts -> facts @ try_ b (next w a)

(* If [b * w + w <= a * w] can't be, then [a <= b]. *)
let refute (t : Scope.t) w sign a b =
  if Scope.prove t a.times b.times = None then begin
    let h = t.fresh () in
    let more : Order.fact = { left = Term.shift 1 b.times; right = a.times; proof = h } in
    let settle proof =
      let proof = Text.app "Machine.total" [ Term.show a.times; Term.show b.times; "(λ h. h)"; Scope.lambda h proof ] in
      Scope.learn t [ { left = a.times; right = b.times; proof } ] in
    Option.iter settle (Path.contradiction (Path.extend t.path [ more; scale w sign (next w b) a h ]))
  end

(* [w] times a constant, with names for the sums on the way. *)
let constant (t : Scope.t) w n =
  let sum op a b = Scope.name t (Term.combine op a b) in
  let unit_ = if Z.sign n < 0 then sum Minus Term.zero w else w in
  let plus size a b =
    let value = sum Plus a b in
    t.path <- { t.path with products = ((Term.show unit_, Z.to_string size), value) :: t.path.products };
    value in
  let product =
    if Z.sign n = 0 then Term.zero
    else Resolved.multiple ~known:(fun size -> Path.product t.path unit_ size) ~plus (Z.abs n) unit_ in
  let times = Digits.literal n in
  { times; product; exact = flip w times (Product.proof (Term.show w) n ~swapped:false) }

(* Name the product of two integers that both vary, and say what follows from the bounds of each
   side and from the other products with a side in common. *)
let rec name (t : Scope.t) x y =
  let v = Scope.atom t in
  Scope.define t v (Term.atom (Text.app "Times.product" [ Term.show x; Term.show y ]));
  (* A constant times one side can bound the product. One such bound from above and one from below
     are enough. *)
  let bounded = ref [] in
  let compare_all m w =
    match sign t w with
    | None ->
      let equal other = Scope.learn t (alike t w m other @ alike t w (next w m) other @ alike t w m (next w other)) in
      List.iter equal (others t w)
    | Some sign ->
      bound t ~bounded w sign m;
      divided t w m;
      let quotient n = List.exists (fun ((_, y), (q, _)) -> Term.equal y w && Term.equal q n) t.path.quotients in
      let meet other =
        if quotient m.times || quotient other.times then (refute t w sign m other; refute t w sign other m);
        Scope.learn t (compare_ t w sign m other @ compare_ t w sign other m) in
      List.iter meet (others t w) in
  compare_all { times = x; product = v; exact = "refl" } y;
  compare_all { times = y; product = v; exact = flip x y "refl" } x;
  t.path <- { t.path with areas = ((x, y), v) :: t.path.areas };
  v

and bound t ~bounded w ((above, _) as sign) m =
  let from upper =
    let limited n =
      let small = Z.leq (Z.abs n) Z.one and side = upper = above in
      if small || not (List.mem side !bounded) then begin
        ignore (Scope.number t n);
        let limit = constant t w n in
        let a, b = if upper then m, limit else limit, m in
        Scope.learn t (Option.to_list (Option.map (scale w sign a b) (Scope.prove t a.times b.times)));
        if not small then bounded := side :: !bounded
      end in
    Option.iter limited (Limits.endpoint t.path.order t.goal.anchors m.times ~upper) in
  List.iter from [ false; true ]

(* A quotient times its divisor leaves the remainder. A test like [m <= n / w] limits [m * w],
   although the program doesn't write [n / w * w]. *)
and divided t w m =
  let quotients = List.filter (fun ((_, y), _) -> Term.equal y w) t.path.quotients in
  let whole ((x, _), (q, r)) =
    if Term.equal q m.times then
      let from positive =
        Scope.learn t (Scope.equal (Term.combine Plus m.product r) x
          (Text.app "Quotient.split" (List.map Term.show [ x; w; m.product ] @ [ positive; m.exact ]))) in
      Option.iter from (Scope.prove t one w) in
  List.iter whole quotients;
  let limits (_, (q, _)) =
    if Path.area t.path q w = None && Scope.prove t m.times q <> None then ignore (name t q w) in
  if not (List.exists (fun (_, (q, _)) -> Term.equal q m.times) quotients) then List.iter limits quotients
