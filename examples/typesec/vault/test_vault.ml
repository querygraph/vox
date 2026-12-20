(* Compare the full public reply, store call and audit. Tests can observe
   a query or audit, but the selected callback itself has no effects. *)
open Typesec
open Typesec_memory
open Fixture

let () =
  let store, _ = Store.in_memory () in
  let public = record Public "Match A" and hidden = record Secret "Match B" in
  let last = record Public "Match C" in
  let invalid = Record.with_invalid_at (Some at) public in
  let later = record ~edit:(Record.valid_from (Time.of_seconds 12L)) Public "match future" in
  let expired = record ~edit:(Record.expires_at at) Public "match old" in
  let denied = record ~edit:(Record.for_purposes ["medical"]) Public "match private" in
  let offsite = record ~where:other Public "match Bob" in
  let entity = Record.entity "Vox" "language" in
  let tagged = record ~edit:(Record.with_entities [entity]) Internal "match Vox" in
  let empty = record Public "unrelated" in
  let calls = ref [] and audits = ref [] in
  let reply = ref (fun (_ : Store.query) -> Ok []) in
  let controlled = {store with query = (fun q ->
      require "the store must see an unbounded request" (q.limit = None);
      calls := q :: !calls;
      !reply q)} in
  let reference = configured (Vault.create controlled) in
  let fast = configured (Vault_adapter.create controlled) in
  Vault.add_audit_sink (fun event -> audits := event :: !audits);
  let trials = ref 0 in
  let compare cap request ceiling =
    let observe vault =
      calls := []; audits := [];
      let response = Vault.recall vault space cap request Policy.empty_context ceiling in
      response, !calls, !audits in
    let expected = observe reference in
    let actual = observe fast in
    require "changed reply, store request or audit" (actual = expected);
    incr trials;
    actual in
  let check limit rows =
    match compare read (query limit) Label.public with
    | Ok result, [_], [event] ->
        require "missing audit" (event.action = "memory:read" && event.subject = "reader");
        require "missing or unexpected occurrences"
          (ids result.hits = List.map Record.id rows && result.redacted = [])
    | _ -> failwith "expected a successful read" in

  (* Even a buggy trusted store must not turn a refusal into a payload. *)
  reply := (fun _ -> Ok (List.init 1023 (fun _ -> hidden)
                          @ [invalid; offsite; later; expired; denied; public; public; last]));
  check 0 [];
  check (-1) [];
  check 2 [public; public];
  check max_int [public; public; last];
  require "wrong-space capability reached the store"
    (match compare wrong (query 2) Label.public with
     | Error (Error.Space_mismatch _), [], [] -> true | _ -> false);
  reply := (fun _ -> Error (Error.Backend "offline"));
  List.iter (fun n ->
      require "store failure disappeared"
        (match compare read (query n) Label.public with
         | Error (Error.Store (Error.Backend "offline")), [_], [] -> true | _ -> false))
    [0; 1; max_int];

  (* Hold validity fixed and advance only the retention clock. *)
  let select retention_at =
    let vis = Visibility.create ~space_id:(Space.resource_id space) ~purpose:None
        ~valid_at:Time.unix_epoch ~retention_at ~include_quarantined:false in
    Vault_adapter.select vis [hidden;expired;last] ~ceiling:Label.Public ~limit:1 in
  require "premature expiry" (select Time.unix_epoch = [Record.id expired]);
  require "reused pre-expiry decision" (select at = [Record.id last]);

  let random = Random.State.make [|2012;8102|] in
  let choices = [|empty; later; hidden; tagged; invalid; expired; denied; public; public; last|] in
  let cases = [[]; [hidden;last]; [tagged;tagged;last]; [empty;public;hidden;last];
               List.init 1024 (fun _ -> empty) @ [public;public;last];
               List.init 1024 (fun _ -> hidden) @ [invalid;last]; List.init 1031 (fun _ -> last)]
    @ List.init 32 (fun _ -> List.init (Random.State.int random 57)
        (fun _ -> choices.(Random.State.int random (Array.length choices)))) in
  let requests = [query 0; query 1; query 2; query 8; query max_int;
                  { (query 2) with limit = None };
                  { (query 4) with include_quarantined = true };
                  { (query 4) with text_contains = None; entity = Some "Vox" };
                  { (query 2) with text_contains = None }] in
  List.iter (fun rows ->
    reply := (fun q -> Ok (List.filter (Store.matches q) rows));
    List.iter (fun q ->
        let check_level clearance =
          match compare read q clearance with
          | Ok _, [_], [_] -> ()
          | _ -> failwith "expected one request and one audit" in
        check_level Label.public; check_level Label.internal;
        check_level Label.sensitive; check_level Label.secret) requests) cases;
  require "missing comparisons" (!trials = 8 + 4 * List.length cases * List.length requests);
  Printf.printf "%d identical TypeSec replies, requests and audits. Both expiry boundaries passed.\n" !trials
