open Thread

let badge comment =
  let n = count comment in
  if n = most then "99+" else string_of_int n

let () =
  let reply = { likes = 0; replies = [] } in
  let thread n = { likes = 3; replies = List.init n (fun _ -> { likes = 1; replies = [ reply ] }) } in
  Printf.printf "%s %s %d\n" (badge (thread 2)) (badge (thread 70)) (like reply).likes
