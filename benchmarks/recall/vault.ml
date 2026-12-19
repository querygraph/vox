(* One public reader, 8,192 ranked text matches, at most eight visible hits.
   Compare a full vault request with a request on the same fixed ranking. *)
open Typesec
open Typesec_memory

let check name value = if not value then failwith name
let ok = function Ok x -> x | Error e -> failwith (Error.to_string e)
let n = 8192
let grain = 512
let limit = 8
let text = "Espresso"

let policy = {|
roles:
  - name: keeper
    permissions: [read, write]
    resources: ["memory/**"]
  - name: reader
    permissions: [read]
    resources: ["memory/user:alice/**"]
assignments:
  - subject: "agent:keeper"
    roles: [keeper]
  - subject: "agent:reader"
    roles: [reader]
|}

let access () =
  let engine = Rbac.engine (Result.get_ok (Rbac.of_yaml policy)) in
  let space = Space.create "user:alice" "profile" in
  let resource = Space.resource_id space in
  let cap (type p) (perm : p Perm.t) subject : (p, Space.resource) Capability.t =
    Result.get_ok (Capability.mint perm engine ~subject ~resource ())
  in
  let read = cap Perm.read "agent:reader" and write = cap Perm.write "agent:keeper" in
  space, engine, read, write

(* Make a fixture in the store's persistence format. Real writes supply
   both labels. Replace only the IDs and times so host clock adjustments
   and fresh random IDs cannot change the ranking or hash table order. *)
let id i = Printf.sprintf "mem-%040x" i

let populate stride space engine write =
  let seed, _ = Store.in_memory () in
  let writer = Vault.create seed |> Vault.with_policy engine in
  let template label =
    let draft = Record.draft Space.Profile (Record.text text) Record.Operator in
    let key = ok (Vault.remember writer space write (Record.with_label label draft)) in
    let record = Option.get (Result.get_ok (seed.get key)) in
    match Record.stored_to_json record with
    | Json.Object fields -> fields
    | _ -> failwith "stored record"
  in
  let public = template Label.Public and hidden = template Label.Internal in
  let store, size = Store.in_memory () in
  for i = 1 to n do
    let fields = if i mod stride = 0 then public else hidden in
    let instant = Json.String (Time.to_string (Time.of_seconds (Int64.of_int i))) in
    let fill = function
      | "id", _ -> "id", Json.String (id i)
      | (("observed_at" | "valid_from") as key), _ -> key, instant
      | field -> field
    in
    let row = Result.get_ok (Record.stored_of_json (Json.Object (List.map fill fields))) in
    Result.get_ok (store.put row)
  done;
  check "storage" (size () = n);
  store

(* Capture the actual unbounded query from an authorized read. This
   fixture has no expiry, quarantine, validity or purpose exclusions. *)
let capture (store : Store.t) stride read =
  let captured = ref None in
  let query (q : Store.query) =
    check "premature limit" (q.limit = None);
    let rows = store.query q in
    captured := Some (q, Result.get_ok rows);
    rows
  in
  let expected = read { store with query } in
  let request, rows = Option.get !captured in
  let rank () = Result.get_ok (store.query request) in
  check "stable store" (List.length rows = n && rank () = rows);
  List.iteri (fun i r ->
      check "rank" (Record.id r = id (n - i));
      check "label" ((Record.label r = Label.Public) = (i mod stride = 0))) rows;
  let wanted = List.init limit (fun i -> id (n - i * stride)) in
  check "public prefix" (expected.Recall.redacted = []
       && List.map (fun (h : Recall.recalled) -> h.id) expected.hits = wanted);
  request, rows, rank, expected, wanted

let freeze_at resource (request : Store.query) rows =
  let time = Option.get request.valid_at in
  let view = Visibility.create ~space_id:resource ~purpose:None ~valid_at:time
      ~retention_at:time ~include_quarantined:false in
  fun () -> Typesec_vox.freeze view rows

(* Each successful iteration prints the length of the reference prefix.
   Full reads must agree on all returned fields. Stage measurements keep
   the result opaque, so they pay only for the named operation. *)
let repeat f count =
  for _ = 1 to count do
    ignore (Sys.opaque_identity (f ()));
    Printf.printf "%d\n" limit
  done

let using make count =
  Aurox.Parallel.with_pool (fun pool -> repeat (make pool) count)

let workload ~jobs stride side part =
  check "domain budget" (jobs > 0 && Aurox.Parallel.capacity >= jobs);
  let space, engine, reader, writer = access () in
  let store = populate stride space engine writer in
  let q = { (Recall.text text) with limit = Some limit } in
  let read vault =
    ok (Vault.recall vault space reader q Policy.empty_context Label.public)
  in
  let apply vault = Vault.with_policy engine vault in
  let reference source = read (apply (Vault.create source)) in
  let request, rows, rank, expected, wanted = capture store stride reference in
  let freeze = freeze_at (Space.resource_id space) request rows in
  let frozen = freeze () in
  let search ?pool jobs () =
    let ids = Typesec_vox.search ?pool ~jobs ~grain ~limit ~ceiling:Label.public frozen in
    check "visible IDs" (ids = wanted)
  in
  let fetch source =
    let query vault () = check "vault reply" (read vault = expected) in
    match side with
    | "plain" -> fun count -> repeat (query (apply (Vault.create source))) count
    | "vox" -> using (fun pool ->
        query (apply (Typesec_vox.create_vault ~pool ~jobs ~grain source)))
    | _ -> invalid_arg "vault implementation"
  in
  search 1 ();
  match part with
  | "full" -> fetch store
  | "ranked" -> fetch { store with query = (fun _ -> Ok rows) }
  | "store" -> repeat rank
  | "freeze" -> repeat freeze
  | "search" -> using (fun pool -> search ~pool jobs)
  | _ -> invalid_arg "stage"

let prepare side case jobs =
  match String.split_on_char '-' case with
  | [part; density] ->
      let stride = match density with
        | "sparse" -> 64 | "public" -> 1 | _ -> invalid_arg "density"
      in
      let run = workload ~jobs:(int_of_string jobs) stride side part in
      Gc.full_major ();
      run
  | _ -> invalid_arg case

let () =
  match Array.to_list Sys.argv with
  | [_; side; "profile"; case; jobs; _] ->
      Meter.allocations (prepare side case jobs)
  | [_; side; case; jobs; reps; _] ->
      Meter.measure (prepare side case jobs) (int_of_string reps)
  | _ -> invalid_arg "expected a vault trial"
