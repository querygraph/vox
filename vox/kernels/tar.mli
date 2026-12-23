(** The little of tar that sends a program to the kernels. *)

val add : string -> (string * string) list -> string
(** Add files at the end of an archive. *)

val find : (string -> bool) -> string -> string option
(** The contents of the first file with such a name. *)
