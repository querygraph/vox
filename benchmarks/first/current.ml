(* Link the checked objects and TypeSec 1.1.0's public storage API. *)
open Ground
module M = Typesec_memory
module B = Batch_vault

let store = function
  | "first" -> fst (M.Store.in_memory ())
  | "ranked" | "direct" | "reuse" | "group" -> Ranked_store.create ()
  | name -> invalid_arg name

(* Same clearance, purpose and validity. If no record expires, later
   authorized calls can take a shorter prefix of a previous answer.
   The vault still checks and releases each occurrence independently.
   This is a serial benchmark control, deliberately favorable to reuse. *)
let reuse scene width () =
  let previous = ref None in
  let select visibility rows ~ceiling ~limit =
    match !previous with
    | Some (level, budget, answer) when level = ceiling && limit <= budget ->
        List.take limit answer
    | _ ->
        let answer = Vault_adapter.select visibility rows ~ceiling ~limit in
        if List.for_all (fun row -> M.Record.expires_at_of row = None) rows then
          previous := Some (ceiling, limit, answer);
        answer in
  let source = B.shared_query scene.store in
  read_many scene width (M.Vault.create_with_content_search select source) ()

let prepare scene ~side ~width ~jobs ~prepared =
  match side, prepared with
  | ("ranked" | "first"), false ->
      fun _ -> read_many scene width (Vault_adapter.create scene.store)
  | "direct", false ->
      (* The serial control also performs a single physical query.
         It computes facts on demand for each authorized request. *)
      fun _ () ->
        let source = B.shared_query scene.store in
        read_many scene width (Vault_adapter.create source) ()
  | "reuse", false -> fun _ -> reuse scene width
  | "group", false ->
      let requests = Iarray.init width (fun i ->
          B.{cap = Fixture.read; ceiling = M.Label.Public; limit = Some (limit width i)}) in
      fun pool () ->
        let results = B.recall ?pool ~jobs ~grain:1 ~policy:Fixture.engine
            ~store:scene.store ~space:Fixture.space ~context:Typesec.Policy.empty_context
            ~query:scene.request requests in
        Fixture.require "wrong reply count" (Iarray.length results = width);
        Iarray.iteri (fun i r ->
          Fixture.require "different grouped reply" (Fixture.ok r = scene.expected.(i))) results
  | "direct", true ->
      let visibility, rows = matches scene in
      let facts = List.map (Vault_adapter.facts visibility) rows in
      fun _ -> check_ids scene width (fun limit ->
          Aurox.First.select ~limit (Recall.decide Verified.Public) facts)
  | "group", true ->
      let visibility, rows = matches scene in
      let facts = List.map (fun row -> Queries.Shared (Vault_adapter.facts visibility row)) rows in
      let view = Aurox.Snapshot.(acquire (create facts)) in
      let requests = Iarray.init width (fun i -> limit width i, Verified.Public) in
      fun pool () ->
        let results = Queries.search ?pool ~jobs ~grain:1 view requests in
        Fixture.require "wrong answer count" (Iarray.length results = width);
        Iarray.iteri (fun i ids -> Fixture.require "different grouped IDs" (ids = scene.wanted.(i))) results
  | _ -> invalid_arg "unsupported current reader"
