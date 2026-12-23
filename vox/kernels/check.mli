(** Check generated modules with both kernels, in a directory of their own. *)

val run : jobs:int -> files:(string * string) list -> claims:string list -> string * string
(** The whole output, for {!Log.read}, and the digest of the library that was used. *)

exception Refused of string
(** The output, when the elaborator or a kernel doesn't accept the modules. *)

val goals : jobs:int -> (string * string) list -> string option
(** What the elaborator says is left to prove at each hole. This is only for messages. *)
