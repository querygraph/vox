(* An opt-in TypeSec 1.1.0 backend. Publish the lookup table and ranking
   together. A row is immutable and shared by both persistent indices. *)
open Typesec_memory

module S = Aurox.Snapshot
module Id = Map.Make (String)
module Rank = Map.Make (struct
    type t = Time.t * Space.id
    let compare (time, id) (other, key) =
      match Time.compare time other with
      | 0 -> String.compare id key
      | order -> order
  end)

type index = { rows : Record.stored Id.t; rank : Record.stored Rank.t }

let key row = Record.observed_at row, Record.id row

let remove id old s =
  { rows = Id.remove id s.rows; rank = Rank.remove (key old) s.rank }

let replace row s =
  let id = Record.id row in
  let rank =
    match Id.find_opt id s.rows with
    | Some old when Time.compare (Record.observed_at old) (Record.observed_at row) <> 0 ->
        Rank.remove (key old) s.rank
    | _ -> s.rank in
  { rows = Id.add id row s.rows; rank = Rank.add (key row) row rank }

let matches s (q : Store.query) =
  match q.limit with
  | Some n when n <= 0 -> []
  | limit ->
      (* Fold from the oldest and prepend each match. This also gives
         descending IDs when two observations have the same time. *)
      let rows = Rank.fold (fun _ row acc ->
          if Store.matches q row then row :: acc else acc) s.rank [] in
      match limit with None -> rows | Some n -> List.take n rows

let create () =
  let cell = S.create { rows = Id.empty; rank = Rank.empty } in
  let current () = S.read (S.acquire cell) in
  (* Only a pure edit can be retried. A failed operation has no store
     effect. Store.make retains its sequential batch semantics. *)
  let rec change edit =
    let seen = S.acquire cell in
    match edit (S.read seen) with
    | Error e -> Error e
    | Ok (next, answer) ->
        if S.publish cell ~seen next then Ok answer else change edit in
  let put row = change (fun s -> Ok (replace row s, ())) in
  let get id = Ok (Id.find_opt id (current ()).rows) in
  let query q = Ok (matches (current ()) q) in
  let invalidate id at =
    change (fun s ->
        match Id.find_opt id s.rows with
        | None -> Error (Error.Backend ("no record " ^ id))
        | Some old ->
            let next = match Record.invalid_at old with
              | None -> replace (Record.with_invalid_at (Some at) old) s
              | Some _ -> s in
            Ok (next, ())) in
  let tombstone id =
    change (fun s ->
        match Id.find_opt id s.rows with
        | Some old -> Ok (remove id old s, true)
        | None -> Ok (s, false)) in
  Store.make ~put ~get ~query ~invalidate ~tombstone ()
