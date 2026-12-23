(** Finished checks in a local folder. Each is under the digest of everything that went into it, and
    a later run uses it again after it has audited all of it. *)

type tools
(** The programs that a result depends on. *)

val tools : Compiler.t -> tools

val key : tools -> cases:int -> Project.t -> string

val mem : root:string -> string -> bool

val obtain :
  root:string -> tools -> jobs:int -> cases:int -> ?runtime:(unit -> Yojson.Safe.t * (string * string) list) ->
  ?progress:(string -> unit) -> Compiler.t -> Project.t -> string -> Entry.t
(** Find the check with this key, or do it. A private edit to a library usually leaves the AnTT of
    its callers alone, so this can also use the kernel run of another check with the same AnTT. *)

val find : root:string -> Project.t -> string -> Entry.t
(** Audit the check with this key against the current sources, without the compiler or AnTT. *)

val verify : string -> Project.t -> Entry.t
(** The same for a check in any folder. *)

val copy : Entry.t -> string -> unit
(** Keep a check in a new folder of its own. *)

val libraries : string
(** Where such a folder has those of the libraries that it relies on. *)

val result : Checked.t -> Yojson.Safe.t
(** What the kernels confirmed, and the digests of what they checked. *)
