(* Group authorized requests for the same ranked content query. The
   trusted coordinator supplies a policy, context and clearances. Only
   immutable recall facts and per-request decisions go to the workers. *)
module M = Typesec_memory
module S = Aurox.Snapshot

type request = {
  cap : Typesec.Perm.read M.Vault.cap;
  ceiling : M.Label.t;
  limit : int option;
}

type search = { visibility : M.Visibility.t; level : Verified.level; count : int }

(* A batch fixes space, purpose, validity and quarantine policy. Each
   vault call takes its own retention time. Share facts across requests
   only when the record has no expiration time. *)
type facts = Shared of Recall.row | Timed of Recall.row iarray

let prepare searches row =
  let project search = Vault_adapter.facts search.visibility row in
  match M.Record.expires_at_of row with
  | None -> Shared (project (Iarray.get searches 0))
  | Some _ -> Timed (Iarray.map project searches)

let decide i level = function
  | Shared row -> Recall.decide level row
  | Timed rows -> Recall.decide level (Iarray.get rows i)

let select ?pool ~jobs ~grain rows searches =
  let facts = if Iarray.length searches = 0 then [] else List.map (prepare searches) rows in
  let view = S.acquire (S.create facts) in
  let requests = Iarray.mapi (fun i s -> s.count, decide i s.level) searches in
  Aurox.First.batch ?pool ~jobs ~grain view requests

(* The first authorized query acquires the ranking. A refusal never
   reaches this function. Even a failed read is shared within the group. *)
let shared_query (store : M.Store.t) =
  let saved = ref None in
  let query q =
    match !saved with
    | None ->
        let response = store.query q in
        saved := Some (q, response);
        response
    | Some (seen, response) when q = seen -> response
    | Some _ -> invalid_arg "different store queries in a single content batch" in
  { store with query }

(* Pause at the public selector hook after the vault authorizes the
   request. Resume on the coordinator so the vault itself checks every
   proposed occurrence, releases content and writes the audit. *)
let recall ?pool ~jobs ~grain ~policy ~store ~space ~context ~(query : M.Recall.query) requests =
  if jobs <= 0 || grain <= 0 then invalid_arg "positive jobs and grain required";
  if query.valid_at = None || (query.text_contains = None && query.entity = None) then
    invalid_arg "a content query at a fixed validity time is required";
  let module Local = struct
    type _ Effect.t += Select : search -> string list Effect.t
  end in
  let records = ref [] in
  let waiting : (search * (string list, unit) Effect.Deep.continuation) list ref = ref [] in
  let suspend visibility rows ~ceiling ~limit =
    records := rows;
    let search = { visibility; level = Vault_adapter.level ceiling; count = limit } in
    (* Native only. The public selector type cannot carry an OxCaml
       local handler token. Only [start] below calls this private vault. *)
    (Effect.perform [@alert "-unsafe_effects"]) (Local.Select search) in
  let vault = M.Vault.create_with_content_search suspend (shared_query store)
              |> M.Vault.with_policy policy in
  let results = Array.make (Iarray.length requests) None in
  let start i r =
    let q = { query with limit = r.limit } in
    match M.Vault.recall_at vault space r.cap q context r.ceiling with
    | result -> results.(i) <- Some result
    | effect (Local.Select search), k -> waiting := (search, k) :: !waiting in
  let resume ids =
    match !waiting with
    | [] -> failwith "more answers than pending searches"
    | (_, k) :: tail ->
        waiting := tail;
        Effect.Deep.continue k ids in
  let cancel () =
    List.iter (fun (_, k) ->
        try Effect.Deep.discontinue k Exit with Exit -> ()) !waiting in
  Fun.protect ~finally:cancel (fun () ->
    Iarray.iteri start requests;
    if !waiting <> [] then begin
      waiting := List.rev !waiting;
      let searches = Iarray.of_list (List.map fst !waiting) in
      let ids = select ?pool ~jobs ~grain !records searches in
      Iarray.iter resume ids
    end;
    Iarray.init (Array.length results) (fun i -> Option.get results.(i)))
