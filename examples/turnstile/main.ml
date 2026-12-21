let report events =
  if Gate.valid 2 0 events then
    Printf.printf "loop %d, fold %d\n"
      (Gate.count 2 0 events) (Gate.accumulate 2 0 events)

let () =
  report [: false; true :];
  report [: true; false :];
  report [: true; true; true; false :]
