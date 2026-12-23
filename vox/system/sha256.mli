(** SHA-256, in lower-case hexadecimal. *)

val string : string -> string

val file : string -> string
(** Hash the bytes of one read of the file, without keeping them. *)
