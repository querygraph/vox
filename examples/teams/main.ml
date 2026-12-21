let () =
  let first = Badge.issue "Ari" Badge.Member true false in
  let second = Badge.issue "Sol" Badge.Operator true false in
  let teams = [: [first; second]; []; [second] :] in
  Aurox.Parallel.with_pool (fun pool ->
    let result = Roster.freeze pool teams in
    assert (Iarray.for_all Fun.id (Roster.review pool teams));
    Iarray.iter (fun team ->
      Printf.printf "[%s] %b\n"
        (String.concat ", " (Badge.owners team))
        (List.exists Badge.admitted team)) result)
