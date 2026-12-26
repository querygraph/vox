(** AnTT proofs from the arithmetic search. *)

(** A proof would have to repeat one inequality this many times. *)
exception Large of Z.t

(** Proves the goal, or a contradiction if there is none. The [anchors] are used only if the
    goal doesn't hold on every machine. [assume] gives the premise for such a name. A proof may
    repeat a name [limit] times. *)
val search : anchors:(unit -> (string * Z.t) list) -> assume:(string -> string) -> limit:int -> Order.search
