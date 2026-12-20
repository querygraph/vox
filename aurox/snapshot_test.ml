module S = Aurox.Snapshot

let check reason ok = if not ok then failwith reason
let current store = S.read (S.acquire store)

let identity () =
  let first = ["A"; "A"] in
  let store = S.create first in
  let a = S.acquire store and b = S.acquire store in
  let foreign = S.acquire (S.create first) in
  check "foreign publication" (not (S.publish store ~seen:foreign []));
  check "valid publication" (S.publish store ~seen:a ["B"]);
  check "stale publication" (not (S.publish store ~seen:b []));
  check "rejected write changed value" (current store = ["B"]);
  check "restore previous value" (S.publish store ~seen:(S.acquire store) first);
  check "A to B to A revived the initial view" (not (S.publish store ~seen:a []));
  let same = S.acquire store in
  check "equal data" (S.publish store ~seen:same first);
  check "equal update reused the token" (not (S.publish store ~seen:same []));
  check "retained view" (S.read a = first && S.read b = first && current store = first)

(* A stress test needs competing writers. Unlike a Parallel.init
   callback the operation deliberately mutates shared state. *)
let together n (f : (int -> 'a) @ portable) =
  let spawn = (Domain.Safe.spawn [@alert "-do_not_spawn_domains"]) in
  let domains = List.init (n - 1) (fun i -> spawn (fun () -> f (i + 1))) in
  let result = f 0 in
  result :: List.map Domain.join domains

let race n =
  let store = S.create (-1) in
  let seen = S.acquire store in
  let winners = together n (fun i -> if S.publish store ~seen i then Some i else None) in
  check "two writers published from one view"
    (List.filter_map Fun.id winners = [current store] && S.read seen = -1)

let increments n =
  let state i = i, [i; -i; i] in
  let store = S.create (state 0) in
  let inspect view =
    let i, rows = S.read view in
    check "mixed revision" ((i, rows) = state i);
    i in
  let rec advance () =
    let seen = S.acquire store in
    let i = inspect seen in
    if S.publish store ~seen (state (i + 1)) then check "changed old value" (inspect seen = i)
    else advance () in
  let each = 1024 in
  let views = together n (fun _ ->
    let saved = S.acquire store in
    let i = inspect saved in
    for _ = 1 to each do advance () done;
    i, saved) in
  check "lost update" (current store = state (each * n));
  Gc.full_major ();
  List.iter (fun (i, view) -> check "late read" (inspect view = i)) views

let () =
  identity ();
  let n = min 8 Aurox.Parallel.capacity in
  race n;
  increments n;
  Printf.printf "%d snapshot writers, %d committed updates. Retained views stayed stable.\n"
    n (n * 1024)
