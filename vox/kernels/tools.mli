(** Where AnTT runs: the two programs of its release in Docker, or a developer's own. *)

type t = {
  command : string list;  (** What to put before a command, so that it runs beside AnTT. *)
  elaborator : string;
  checker : string;
  library : string;  (** An archive with AnTT's standard library. *)
  library_digest : string;
  binaries : string list option;  (** The digests that the release must report about itself. *)
}

val find : unit -> t

val wrap : string list -> string list
(** Run the command on another host, if the user chose one. *)

val revision : string Lazy.t
(** The commit of AnTT that Vox was reviewed with. *)

val identity : unit -> string list * string
(** The digests of the programs and of the library, without starting the release. *)
