let show = function None -> "-" | Some x -> x

let () =
  let morning = ["oak"; "pine"; "oak"] in
  let queues = [[]; morning; ["elm"]] in
  assert (List.for_all Inbox.safe queues);
  print_endline (String.concat ", " (List.map show (Inbox.heads queues)));
  print_endline (String.concat ", " (List.map show (Inbox.suffixes morning)))
