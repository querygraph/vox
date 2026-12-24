open Filter

let () =
  let steps = compile (Both (Unread, Not Starred)) in
  let show mail = match run mail steps [] with [ answer ] -> answer | _ -> assert false in
  Printf.printf "%d steps: %b %b\n" (List.length steps)
    (show { unread = true; starred = false })
    (show { unread = true; starred = true })
