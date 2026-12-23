(** Run another program and wait for it. *)

type status = Exited of int | Killed of int  (** by this signal *)

type result = { status : status; out : string; err : string }

exception Timeout

val find : string -> string option
(** The program with this name on the PATH, or the path itself if it has a slash. *)

val run :
  ?directory:string -> ?environment:(string * string) list -> ?input:string -> ?together:bool ->
  ?seconds:float -> string list -> result
(** [environment] replaces the whole environment. With [together], [out] has both streams in the
    order in which they were written. After [seconds] the program is stopped, and this raises
    {!Timeout}. *)

val environment : unit -> (string * string) list
