(** The little of tar that sends a program to the kernels, and makes the image that has them. *)

val add : string -> (string * string) list -> string
(** Add files at the end of an archive. *)

type entry = File of string | Program of string | Link of string  (** to a program of the archive *)

val create : (string * entry) list -> string
(** An archive that has nothing of this computer in it, such as an owner or a time. *)

val find : (string -> bool) -> string -> string option
(** The contents of the first file with such a name. *)

val all : (string -> bool) -> string -> (string * string) list
(** Every file with such a name, and its contents. *)
