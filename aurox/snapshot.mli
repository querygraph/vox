(** Publish complete immutable revisions. Keep the entire reachable
    value stable for as long as any reader might hold a view. *)

@@ portable

type 'a view : sync_data with 'a
type 'a t : sync_data with 'a

val create : 'a -> 'a t
(** [create value] starts a new store at a fresh revision. *)

val acquire : 'a t -> 'a view
(** [acquire store] chooses the current revision with one atomic load.
    A reader can share this view across workers before a batch starts. *)

val read : 'a view -> 'a
(** [read view] returns the value at acquisition, even after later writes.
    A live view keeps that value reachable. *)

val publish : 'a t -> seen:'a view -> 'a -> bool
(** [publish store ~seen value] installs a fresh revision precisely when
    [seen] is still current in [store]. A stale or foreign view leaves
    the store unchanged. A writer that gets [false] can acquire a fresh
    view and recompute its update. Prepare the whole value before calling.
    Replacing a value by itself still invalidates the old token. *)
