(* Test capabilities and real records for the optional TypeSec example. *)
open Typesec
open Typesec_memory

let require reason predicate = if not predicate then failwith reason
let ok = function Ok x -> x | Error e -> failwith (Error.to_string e)
let space = Space.create "user:alice" "profile"
let other = Space.create "user:bob" "profile"

let engine =
  Rbac.engine (Result.get_ok (Rbac.of_yaml {|
roles:
  - name: keeper
    permissions: [read, write]
    resources: ["memory/**"]
  - name: reader
    permissions: [read]
    resources: ["memory/user:alice/**"]
assignments:
  - subject: keeper
    roles: [keeper]
  - subject: reader
    roles: [reader]
|}))

let configured v = Vault.with_policy engine v
let cap (type p) (perm : p Perm.t) subject target : (p, Space.resource) Capability.t =
  Result.get_ok (Capability.mint perm engine ~subject ~resource:(Space.resource_id target) ())

let read = cap Perm.read "reader" space
let wrong = cap Perm.read "keeper" other
let at = Time.of_seconds 10L
let query n = { (Recall.text "match") with limit = Some n; valid_at = Some at }

let record ?(where = space) ?(edit = Fun.id) label text =
  let store, _ = Store.in_memory () in
  let vault = configured (Vault.create store) in
  let draft =
    Record.draft Space.Profile (Record.text text) Record.Operator
    |> Record.with_label label |> Record.valid_from Time.unix_epoch |> edit in
  let id = ok (Vault.remember vault where (cap Perm.write "keeper" where) draft) in
  Option.get (Result.get_ok (store.get id))

let ids hits = List.map (fun (r : Recall.recalled) -> r.id) hits

(* Use the public persistence format to place real records in a chosen
   order, including multiple observations at the same instant. *)
let observed ~id ~time row =
  let replace = function
    | "id", _ -> "id", Json.String id
    | "observed_at", _ -> "observed_at", Json.String (Time.to_string time)
    | field -> field in
  match Record.stored_to_json row with
  | Json.Object fields ->
      Result.get_ok (Record.stored_of_json (Json.Object (List.map replace fields)))
  | _ -> failwith "expected a stored object"
