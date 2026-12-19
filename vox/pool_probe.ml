(* Exercise the production dispatcher directly. The callback deliberately
   has effects here, unlike the pure client accepted by Client.inspect. *)
open Leanox_core

exception Main
exception Worker

let check () =
  let batches = ref 0 and calls = ref 0 in
  let owner = Domain.self () in
  let lock = Mutex.create () in
  let epoch = ref 0 and stale = ref false in
  let extra = min 7 (Parallel.capacity - 1) in
  (* A check capped at one domain still exercises owner failures,
     reentry and shutdown. A release also requires real worker calls. *)
  let one = min 1 extra in
  let saved = Parallel.with_workers (fun dispatch ->
    let batch n main_fails worker_fails =
      incr batches;
      let current = !batches in
      let seen = ref [] in
      Mutex.protect lock (fun () -> epoch := current);
      let main_called = ref false in
      let main () =
        if !main_called || Domain.self () <> owner then failwith "wrong coordinator";
        main_called := true;
        if main_fails then raise Main in
      let run () =
        let first = Mutex.protect lock (fun () ->
          let id = Domain.self () in
          if !epoch <> current || id = owner || List.mem id !seen then stale := true;
          let first = !seen = [] in
          seen := id :: !seen;
          first) in
        if first && worker_fails then raise Worker in
      (match dispatch n ~main run with
       | () when not (main_fails || worker_fails) -> ()
       | exception Main when main_fails -> ()
       | exception Worker when worker_fails && not main_fails -> ()
       | _ -> failwith "wrong dispatch failure priority");
      Mutex.protect lock (fun () ->
        epoch := 0;
        if not !main_called || List.length !seen <> n || !stale then
          failwith "missing, duplicate or late worker");
      calls := !calls + n in
    for _ = 1 to 16 do
      batch 0 false false;
      batch one false (one > 0);
      batch extra false false;
      batch extra true (extra > 0);
      batch one true false;
      batch extra false false
    done;
    let inactive () =
      match dispatch 0 ~main:ignore ignore with
      | exception Invalid_argument _ -> ()
      | () -> failwith "inactive pool accepted work" in
    dispatch extra ~main:inactive inactive;
    inactive) in
  saved ();
  if !stale then failwith "work outlived its batch";
  `Assoc ["batches",`Int !batches; "workers",`Int extra; "calls",`Int !calls]
