(* Workers receive immutable policy inputs alone. The coordinator
   stores a Shared row when every request has the same facts. A Timed
   row contains one entry per request, in the same order. *)
type facts = Shared of Recall.row | Timed of Recall.row iarray

let decide i ceiling facts =
  let row = match facts with
    | Shared row -> row
    | Timed rows -> Iarray.get rows i in
  Recall.decide ceiling row

let search ?pool ~jobs ~grain view requests =
  let prepare i (limit, ceiling) = limit, decide i ceiling in
  Aurox.First.batch ?pool ~jobs ~grain view (Iarray.mapi prepare requests)
