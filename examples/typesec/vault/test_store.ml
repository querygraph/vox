(* Differential checks at the public TypeSec boundary. *)
open Typesec
open Typesec_memory
open Fixture

let rows (s : Store.t) q = Result.get_ok (s.query q)
let all = { Store.empty_query with include_invalidated = true; include_quarantined = true }

let changes () =
  let s = Ranked_store.create () and reference, _ = Store.in_memory () in
  let edits = ref 0 and queries = ref 0 in
  let compare edit =
    let expected = edit reference in
    require "store result" (edit s = expected);
    incr edits;
    expected in
  let request q =
    let result = rows s q in
    require "query result" (result = rows reference q);
    incr queries;
    result in
  let put row = Result.get_ok (compare (fun db -> db.put row)) in
  let old = record Public "match old" and fresh = record Internal "match new" in
  let a = observed ~id:"a" ~time:at old in
  let b = observed ~id:"b" ~time:at fresh in
  let later = Time.add_nanos at 1 in
  let next = observed ~id:"a" ~time:later fresh in
  put a; put b;
  let kept = request all in
  require "ID tie break" (kept = [b; a]);
  put next;
  require "replacement left an old key" (request all = [next; b]);
  put (observed ~id:"a" ~time:later old);
  require "same-time replacement lost the payload" (List.hd (request all) <> next);
  List.iter (fun t -> Result.get_ok (compare (fun db -> db.invalidate "a" t))) [at; later];
  require "invalidated twice" (Record.invalid_at (List.hd (request all)) = Some at);
  require "validity before invalidation"
    (List.length (request { all with valid_at = Some Time.unix_epoch }) = 2);
  require "valid at invalidation" (request { all with valid_at = Some at } = [b]);
  List.iter (fun expected ->
      require "tombstone" (compare (fun db -> db.tombstone "a") = Ok expected)) [true;false];
  require "changed a retained result" (kept = [b; a] && request all = [b]);
  let partial = Store.[Put a; Invalidate { id = "absent"; at }; Put next] in
  require "failed batch" (Result.is_error (compare (fun db -> db.apply_batch partial)));
  require "wrong committed prefix" (request all = kept);
  let random = Random.State.make [|807; 3504|] in
  let pick items = items.(Random.State.int random (Array.length items)) in
  let candidates = [|old;fresh;record Secret "do not show";
                     record ~where:other Public "match other";
                     record ~edit:(Record.for_purposes ["care"]) Public "match care"|] in
  let values = Array.init 96 (fun i ->
    observed ~id:(string_of_int (i mod 24)) ~time:(Time.add_nanos at (i mod 5))
      (pick candidates)) in
  let samples = [|all;Store.empty_query;Store.in_space (Space.resource_id space);
                  { all with max_label = Some Label.Public; text_contains = Some "MaTcH" };
                  { all with valid_at = Some at; any_purpose = ["work"] };
                  { all with valid_at = Some later; kind = Some Space.Profile };
                  { all with text_contains = Some "missing" }|] in
  for _ = 1 to 1024 do
    let row = pick values in
    let id = Record.id row in
    (match Random.State.int random 5 with
     | 0 -> ignore (compare (fun db -> db.tombstone id))
     | 1 -> ignore (compare (fun db -> db.invalidate id at))
     | 2 -> ignore (compare (fun db -> db.apply_batch [Put row; Invalidate { id; at = later }]))
     | _ -> put row);
    require "lookup diverged" (s.get id = reference.get id);
    ignore (request all);
    ignore (request { (pick samples) with limit = pick [|None; Some 0; Some (-1);
                                                          Some 1; Some 4; Some max_int|] })
  done;
  Printf.printf "%d store edits and %d rankings matched the TypeSec reference.\n" !edits !queries

(* Replace the winner between the store query and the vault's content
   release. The first read must use its own list, even for the same ID. *)
let retained_read () =
  let store = Ranked_store.create () in
  let entry text = observed ~id:"winner" ~time:at (record Public text) in
  let a = entry "match old" and b = entry "match new" in
  let put row = Result.get_ok (store.put row) in
  let recall vault = ok (Vault.recall (configured vault) space read (query 1)
                            Policy.empty_context Label.public) in
  let standard () = recall (Vault.create store) in
  put a;
  let old = standard () in
  let read_then_replace q =
    let saved = store.query q in
    put b;
    saved in
  let actual = recall (Vault_adapter.create { store with query = read_then_replace }) in
  let fresh = standard () in
  require "wrong retained content" (old = actual && old <> fresh);
  require "wrong live content" (recall (Vault_adapter.create store) = fresh);
  require "wrong winner" (ids actual.hits = ["winner"] && ids fresh.hits = ["winner"])

let () = changes (); retained_read ()
