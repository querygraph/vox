(** [vox.project.json], which lists the modules of a folder and the libraries that each uses. *)

val file : string

type t = {
  folder : string;
  digest : string;
  targets : Project.t list;  (** In the order of the file. *)
}

val read : string -> t
val find : string -> t option
(** Like [read], or nothing if the folder has no such file. *)

val modules : t -> Project.t list
(** Every module once, after the libraries that it uses. *)

val select : ?using:string list -> ?only:string -> string -> Project.t
(** One module as its folder's project describes it, or with the libraries that the caller names. *)

type snapshot
val snapshot : ?partial:bool -> t -> snapshot
val validate : t -> snapshot -> unit
(** Fail if a file changed in the meantime. *)
