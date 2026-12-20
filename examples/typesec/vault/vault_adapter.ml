(* A TypeSec 1.1.0 store selector. The vault has already checked the
   capability, taken the time and asked the store for all matches. *)
module M = Typesec_memory

let level : M.Label.t -> Verified.level = function
  | Public -> Public
  | Internal -> Internal
  | Sensitive -> Sensitive
  | Secret -> Secret

let facts visibility record =
  let f = M.Visibility.facts visibility record in
  Recall.{
    id = M.Record.id record;
    level = level (M.Record.label record);
    inside = f.inside;
    unrestricted = f.unrestricted;
    valid = f.valid;
    expired = f.expired;
    allowed = f.allowed;
  }

let project visibility record = Some (facts visibility record)

let select visibility records ~ceiling ~limit =
  Ranked.search ~limit ~ceiling:(level ceiling) ~project:(project visibility)
    ~reveal:M.Record.id records

(* Only the vault can turn a checked ID back into a recalled payload. *)
let create store = M.Vault.create_with_content_search select store
