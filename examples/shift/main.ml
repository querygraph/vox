open Shift

let jobs = [Vacant; Field (false, "Jo"); Desk ("Ari", true); Field (true, "Bo")]

let () =
  assert (List.for_all eligible jobs);
  let first = scan jobs in
  assert (first = all jobs);
  Printf.printf "Next up is %s\n" (Option.get first)
