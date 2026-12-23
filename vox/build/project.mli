(** A module with the libraries that it uses. *)

type t = {
  file : string;  (** Its path. *)
  uses : t list;  (** The libraries that it names itself. *)
  offered : bool;  (** Another module uses this one, so it also proves the rules that callers assume. *)
  only : string option;  (** Check one function and what it needs. *)
}

val name : t -> string
val unit_name : t -> string

val closure : t -> t list
(** Every library below it, once, after those that it uses itself. *)

val make : ?only:string -> ?offered:bool -> string -> t list -> t

type sources = (string * string) list
(** Files by name, without a folder. *)

val sources : ?overrides:sources -> ?partial:bool -> t -> sources
(** The implementations, signatures and laws of the module and its libraries. With [partial] a file
    can be missing. *)

val check_paths : t -> unit
(** The files must be real ones and not links. *)
