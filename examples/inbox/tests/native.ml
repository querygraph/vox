(* The only direct call to first here is on a nonempty queue. *)
let count = ref 0

let check xs =
  let expected = match xs with [] -> None | x :: _ -> Some x in
  assert (Inbox.ready xs = (xs <> []));
  assert (Inbox.peek xs = expected);
  assert (Inbox.safe xs);
  if Inbox.ready xs then begin
    assert (Inbox.first xs = expected);
    assert (Inbox.supplied xs (Inbox.first xs))
  end;
  assert (Inbox.heads [[]; xs; []; xs] = [None; expected; None; expected]);
  assert (Inbox.suffixes xs = List.map Option.some xs)

let rec visit n xs =
  check xs;
  incr count;
  if n > 0 then
    List.iter (fun x -> visit (n - 1) (x :: xs)) [0; 1; 2]

let () =
  visit 9 [];
  check (List.init 1024 Fun.id);
  Printf.printf "%d short queues and one queue of length 1024 passed\n" !count
