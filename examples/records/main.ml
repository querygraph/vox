open Badge

let () =
  let alice = issue "Alice" Member true false in
  let bob = issue "Bob" Visitor true false in
  let before = [alice; bob; alice] in
  let after = suspend_all before in
  Printf.printf "before %b %b, after %b\n"
    (admitted alice) (admitted bob) (List.exists admitted after);
  Printf.printf "%s\n" (String.concat ", " (owners after));
  Printf.printf "new owner %d\n" (owner (transfer alice 42))
