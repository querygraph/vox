(* The same fixtures, policy, audit and correctness checks are linked into
   the release and development executables. All records are synthetic. *)
open Typesec
open Typesec_memory
open Fixture

let size = 8192
let limit width i = if width = 1 then 8 else width - i
let grain = 512

type scene = {
  store : Store.t;
  request : Recall.query;
  queries : Recall.query array;
  expected : Vault.split array;
  wanted : Space.id list array;
  write : int -> unit;
  verify : int -> unit;
}

let id i = Printf.sprintf "mem-%040x" i
let time i = Time.add_nanos Time.unix_epoch i
let hit = function
  | "dense" | "miss" -> (fun _ -> true)
  | "sparse" -> (fun i -> i mod 128 = 0)
  | "hidden" | "expired" -> (fun _ -> false)
  | name -> invalid_arg name

let fetch vault request =
  Vault.recall_at vault space read request Policy.empty_context Label.Public |> ok

let setup shape width (store : Store.t) =
  let visible = hit shape in
  let public = record Public "match coffee" and secret = record Secret "match coffee" in
  let row =
    if shape = "expired" then
      let expired = record ~edit:(Record.expires_at at) Public "match coffee" in
      fun _ -> expired
    else fun i -> if visible i then public else secret in
  let put r = Result.get_ok (store.put r) in
  for i = 1 to size do put (observed ~id:(id i) ~time:(time i) (row i)) done;
  let largest = limit width 0 in
  let request =
    if shape = "miss" then { (query largest) with text_contains = Some "absent" }
    else query largest in
  let wanted =
    if shape = "miss" || not (visible size) then []
    else let stride = if shape = "sparse" then 128 else 1 in
      List.init largest (fun i -> id (size - stride * i)) in
  let expected = fetch (configured (Vault.create store)) request in
  require "reference ranking" (ids (fst expected) = wanted && snd expected = []);
  let queries = Array.init width (fun i -> { request with limit = Some (limit width i) }) in
  let wanted = Array.init width (fun i -> List.take (limit width i) wanted) in
  let expected = Array.init width (fun i -> List.take (limit width i) (fst expected), []) in
  (* Move one old row on every write. It matches the same queries but
     cannot be in the expected visible prefix. Alternate two real keys. *)
  let versions = Array.init 2 (fun i -> observed ~id:(id 1) ~time:(time i) (row 1)) in
  let write i = put versions.(i mod 2) in
  let verify i =
    let current = Result.get_ok (store.get (id 1)) in
    require "lost publication" (current = Some versions.(i mod 2)) in
  {store; request; queries; expected; wanted; write; verify}

let audit_count = Domain.Safe.DLS.new_key (fun () -> 0)
let audits () = Domain.Safe.DLS.get audit_count

let observe () =
  Vault.add_audit_sink (fun event ->
    require "bad read audit" (event.action = "memory:read" && event.subject = "reader");
    Domain.Safe.DLS.set audit_count (audits () + 1))

let read_many scene width vault =
  let vault = configured vault in
  fun () ->
    for i = 0 to width - 1 do
      require "different full reply" (fetch vault scene.queries.(i) = scene.expected.(i))
    done

(* The isolated selector starts at the same ranked reply as the vault.
   Authority, matching and projection are outside this particular timer. *)
let matches scene =
  let request = { (Store.in_space (Space.resource_id space)) with
                  text_contains = scene.request.text_contains; valid_at = Some at } in
  let rows = Result.get_ok (scene.store.query request) in
  require "incomplete ranking" (List.length rows = size);
  let vis = Visibility.create ~space_id:(Space.resource_id space) ~purpose:None
      ~valid_at:at ~retention_at:at ~include_quarantined:false in
  vis, rows

let check_ids scene width f =
  fun () -> for i = 0 to width - 1 do require "different IDs" (f (limit width i) = scene.wanted.(i)) done
