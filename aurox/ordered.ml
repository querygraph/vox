(** [filter_map ~jobs ~grain ~limit f rows] keeps at most [limit]
    results of [f], in input order, skipping [None]. The limit must
    be nonnegative. All rows are evaluated using [Parallel.init],
    including rows beyond the limit. The same callback and pool
    requirements apply. If any callback raises, the least index wins. *)
let filter_map ?pool ~jobs ~grain ~limit f rows =
  if limit < 0 then invalid_arg "Aurox.Ordered.filter_map: negative limit";
  let n = Iarray.length rows in
  let decisions =
    Parallel.init ?pool ~jobs ~grain n (fun i -> f (Iarray.get rows i)) in
  let rec collect i left rev =
    if left = 0 || i = n then List.rev rev
    else
      match Iarray.get decisions i with
      | None -> collect (i + 1) left rev
      | Some x -> collect (i + 1) (left - 1) (x :: rev) in
  collect 0 limit []
