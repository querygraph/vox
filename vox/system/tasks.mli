(** Several pieces of work at once, in one domain.

    Only one of them runs OCaml code at a time, and it gives way only while it waits for another
    program. So they can share the compiler's own library, which keeps state between calls, while
    their compilers and provers overlap. *)

val map : at_once:int -> ('a -> 'b) -> 'a list -> 'b list
(** The results in order. After a failure no other piece starts. Once the running ones are done,
    the failure of the earliest piece in the list is raised. The pieces start in order, so this
    is always the same one. *)

val waiting : (unit -> 'a) -> 'a
(** Let the others run during this. It must not touch anything that they use. *)

val once : (unit -> 'a) -> unit -> 'a
(** Do this the first time that somebody needs it, and share the result. *)
