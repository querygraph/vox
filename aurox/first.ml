(** [select ~limit decide rows] keeps the first [limit] results in input
    order, skipping [None]. It stops at the last requested hit. A zero
    limit reads no rows. A negative limit raises [Invalid_argument].

    Use a stable list and a total, deterministic, effect-free decision.
    For callbacks that may fail anywhere, use [Ordered.filter_map]. *)
let select ~limit decide rows =
  if limit < 0 then invalid_arg "Aurox.First.select: negative limit";
  let rec scan left rev pending =
    if left = 0 then List.rev rev
    else match pending with
      | [] -> List.rev rev
      | row :: tail ->
          match decide row with
          | None -> scan left rev tail
          | Some hit -> scan (left - 1) (hit :: rev) tail
  in
  scan limit [] rows

(** [batch ~jobs ~grain view requests] searches one acquired list.
    Each [(limit, decide)] is independent and obeys [select]'s contract.
    Answers follow request order, even when later requests finish first.
    Use positive [jobs] and [grain] and share only immutable data with
    workers. A pool belongs to one coordinator, as in [Parallel.init]. *)
let batch ?pool ~jobs ~grain view requests =
  let rows = Snapshot.read view in
  Parallel.init ?pool ~jobs ~grain (Iarray.length requests) (fun i ->
    let limit, decide = Iarray.get requests i in
    select ~limit decide rows)
