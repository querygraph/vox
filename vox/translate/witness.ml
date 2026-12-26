(* Values for the integers on a path that satisfy everything known there.

   While there are some, the facts can't contradict each other. If they satisfy a new fact too,
   there is no need to solve all of them again, which takes far longer. They are never part of a
   proof. A mistake here could only hide one. *)
module Names = Map.Make (String)

type t = { values : Q.t Names.t; anchors : (string * Z.t) list  (* Names with a value of their own. *) }

let make ~anchors names values =
  { values = Names.of_seq (Seq.zip (List.to_seq names) (Array.to_seq values)); anchors }

(* More names can get a value of their own later. If one of them has another value here, start again. *)
let current ~anchors t =
  if anchors == t.anchors then Some t
  else if List.exists (fun (x, _) -> Names.mem x t.values) anchors then None
  else Some { t with anchors }

let at_most t (a : Term.t) (b : Term.t) =
  let more, right = Term.linear b and less, left = Term.linear a in
  let value x =
    match List.assoc_opt x t.anchors with Some n -> Some (Q.of_bigint n) | None -> Names.find_opt x t.values in
  let add sign (room, free) (x, weight) =
    let weight = sign * weight in
    match value x with
    | Some v -> Q.add room (Q.mul (Q.of_int weight) v), free
    | None -> room, Names.update x (fun k -> Some (Option.value k ~default:0 + weight)) free in
  let start = Q.of_int (more - less), Names.empty in
  let room, free = List.fold_left (add (-1)) (List.fold_left (add 1) start right) left in
  (* A new name can still have any value. Zero will do, unless one of them has to make up for the rest. *)
  let values = Names.union (fun _ v _ -> Some v) t.values (Names.map (fun _ -> Q.zero) free) in
  if Q.sign room >= 0 then Some { t with values }
  else
    let make_up (x, weight) = { t with values = Names.add x (Q.div (Q.neg room) (Q.of_int weight)) values } in
    Option.map make_up (Names.choose_opt (Names.filter (fun _ weight -> weight <> 0) free))
