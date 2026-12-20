(* Compare public TypeSec replies and audits with individual vault reads.
   Only the number of physical queries is allowed to change. *)
open Typesec
open Typesec_memory
open Fixture
module B = Batch_vault

let request cap ceiling limit = B.{ cap; ceiling; limit }

let requests =
  let keeper = cap Perm.read "keeper" space in
  let choices = [|request wrong Secret (Some 1); request read Public (Some 0);
                  request read Public (Some 1); request keeper Secret (Some 2);
                  request keeper Sensitive None; request read Internal (Some (-1));
                  request read Internal (Some max_int)|] in
  Iarray.init 35 (fun i -> choices.(i mod Array.length choices))

let grouped ?pool jobs store q reqs =
  B.recall ?pool ~jobs ~grain:2 ~policy:engine ~store ~space ~context:Policy.empty_context
    ~query:q reqs

let separate (store : Store.t) (q : Recall.query) reqs =
  let vault = configured (Vault.create store) in
  Iarray.map (fun (r : B.request) ->
      Vault.recall_at vault space r.cap { q with limit = r.limit }
        Policy.empty_context r.ceiling) reqs

let expiration expired other =
  (* The two readers may disagree about expiry on the same immutable
     ranking. Every other fact is held fixed. *)
  let search time =
    let visibility = Visibility.create ~space_id:(Space.resource_id space) ~purpose:None
        ~valid_at:Time.unix_epoch ~retention_at:time ~include_quarantined:false in
    B.{ visibility; level = Verified.Public; count = 1 } in
  let results = B.select ~jobs:2 ~grain:1 [expired; other]
      [: search Time.unix_epoch; search at :] in
  require "wrong retention clock" (results = [: [Record.id expired]; [Record.id other] :])

(* Inspect all facts against independent calls, including repeated
   deadlines, equality and clocks ordered differently from the requests.
   A shared timestamp cannot justify sharing any other record field. *)
let clock_groups () =
  let instant i = Time.add_nanos at i in
  let deadlines = List.init 7 (fun i ->
    let level = if i mod 2 = 0 then Label.Internal else Public in
    record ~edit:(Record.expires_at (instant i)) level "match date") in
  let tied = record ~edit:(Record.expires_at (instant 3)) Secret "match tie" in
  let unseen = record ~where:other Public "match elsewhere" in
  let rows = [unseen; tied] @ deadlines @ (tied :: List.rev deadlines) in
  let search i =
    let visibility = Visibility.create ~space_id:(Space.resource_id space) ~purpose:None
        ~valid_at:Time.unix_epoch ~retention_at:(instant i) ~include_quarantined:false in
    B.{ visibility; level = Verified.Internal; count = 2 } in
  let count = ref 0 in
  for a = -1 to 7 do
    for b = -1 to 7 do
      for c = -1 to 7 do
        let group = [: search a; search b; search c :] in
        List.iter2 (fun row chosen ->
          let actual = Iarray.map (fun (s : B.search) ->
              Vault_adapter.facts s.visibility row) group in
          let first = Iarray.get actual 0 in
          let equal = Iarray.for_all ((=) first) actual in
          begin match chosen with
          | Queries.Shared r -> require "different facts were shared" (equal && r = first)
          | Timed entries -> require "wrong per-reader facts" (not equal && entries = actual)
          end;
          incr count) rows (B.prepare group rows)
      done
    done
  done;
  require "missing expiry cases" (!count = 729 * List.length rows);
  Printf.printf "%d record projections matched across three retention clocks.\n" !count

exception Stop

let () =
  clock_groups ();
  let data = Ranked_store.create () in
  let first = observed ~id:"a" ~time:at (record Public "match A") in
  let hidden = observed ~id:"b" ~time:at (record Secret "match B") in
  let expired = observed ~id:"c" ~time:at (record ~edit:(Record.expires_at at) Public "match C") in
  let tagged = record ~edit:(Record.with_entities [Record.entity "Vox" "language"])
      Internal "match Vox" in
  let denied = record ~edit:(Record.for_purposes ["care"]) Public "match private" in
  let unrelated = record ~where:other Public "match other" in
  let put r = Result.get_ok (data.put r) in
  List.iter put [first;hidden;expired;tagged;denied;unrelated];
  expiration expired first;
  let caller = Domain.self () in
  let owner () = require "operation escaped the caller" (Domain.self () = caller) in
  let audits = ref [] and active = ref true and stop = ref false in
  Vault.add_audit_sink (fun event ->
      if !active then begin
        owner ();
        audits := event :: !audits;
        if !stop then raise Stop
      end);
  let physical = ref 0 and offline = ref false and on_query = ref ignore in
  let physical_query q =
    owner ();
    incr physical;
    if !offline then Error (Error.Backend "offline")
    else let result = data.query q in !on_query (); result in
  let store = {data with query = physical_query} in
  let observe f =
    physical := 0;
    audits := [];
    let responses = f () in
    responses, !audits, !physical in
  let total = ref 0 in
  let compare ?pool jobs q reqs =
    let expected, events, calls = observe (fun () -> separate store q reqs) in
    let actual, history, reads = observe (fun () -> grouped ?pool jobs store q reqs) in
    require "different complete replies" (actual = expected);
    require "different audit order" (history = events);
    require "different snapshot count" (reads = min calls 1);
    total := !total + Iarray.length reqs in
  let by_text = query 1 in
  let by_entity = { by_text with text_contains = None; entity = Some "Vox" } in
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun jobs ->
      List.iter (fun q ->
        compare jobs q requests;
        compare ~pool jobs q requests)
        [by_text;by_entity;{by_text with text_contains = Some "missing"}];
      compare ~pool jobs by_text [: :];
      compare ~pool jobs by_text [: request wrong Public None :];
      require "a denied reader reached the store or the audit" (!physical = 0 && !audits = []);
      offline := true;
      compare ~pool jobs by_text requests;
      offline := false)
      [1;2;4;8];
    let before = separate data by_text requests in
    (* Create the replacement before launching the batch so a fixture
       write cannot enter the read audit trail. *)
    let replacement = observed ~id:"a" ~time:at (record Public "match replacement") in
    on_query := (fun () -> put replacement);
    let kept, _, reads = observe (fun () -> grouped ~pool 4 store by_text requests) in
    on_query := ignore;
    require "mixed two rankings" (reads = 1 && kept = before && kept <> separate data by_text requests);
    stop := true;
    require "audit exception disappeared"
      (match observe (fun () -> grouped ~pool 4 store by_text requests) with
       | _ -> false | exception Stop -> true);
    require "released results after failed audit" (List.length !audits = 1);
    stop := false;
    compare ~pool 4 by_text requests);
  (* The vault checks the capability and runs its current policy
     on the coordinator for every matching caller. *)
  let checked = ref [] in
  let policy = Policy.{ check_with_context = fun ~subject ~action ~resource context ->
    owner ();
    checked := subject :: !checked;
    if subject = "reader" then Deny "paused" else check engine ~subject ~action ~resource context } in
  let recall reqs =
    B.recall ~jobs:4 ~grain:1 ~policy ~store ~space ~context:Policy.empty_context
      ~query:by_text reqs in
  let denied = request read Public None in
  let granted = request (cap Perm.read "keeper" space) Public (Some 1) in
  let errors, events, calls = observe (fun () -> recall [: denied; denied :]) in
  let refused = function Error (Error.Policy_denied _) -> true | _ -> false in
  require "policy denial reached the store"
    (Iarray.for_all refused errors && events = [] && calls = 0 && !checked = ["reader";"reader"]);
  checked := [];
  let mixed, events, calls = observe (fun () -> recall [: granted; denied; granted :]) in
  require "another caller's access leaked"
    (match mixed, events with
     | [: Ok ([_], []); error; Ok ([_], []) :], [a;b] ->
         refused error && a.subject = "keeper" && b.subject = "keeper" && calls = 1
         && !checked = ["keeper";"reader";"keeper"]
     | _ -> false);
  List.iter (fun q ->
    require "accepted an unfixed ranking or a listing"
      (match grouped 1 store q requests with
       | _ -> false | exception Invalid_argument _ -> true))
    [{ by_text with valid_at = None }; { by_text with text_contains = None }];
  active := false;
  Printf.printf "%d batch slots matched individual vault calls and ordered audits.\n" !total
