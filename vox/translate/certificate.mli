(** AnTT proofs from the arithmetic search. *)

(** A proof would have to repeat one inequality this many times. *)
exception Large of Z.t

(** [derive ~anchors ~assume ~limit facts goal] proves the goal, or a contradiction if there is
    none. [anchors] are the values of the names that this machine fixes. They are used only if
    the goal doesn't hold on every machine. [assume] gives the premise for such a name. A proof
    may repeat a name [limit] times. *)
val derive : anchors:(string * Z.t) list -> assume:(string -> string) -> limit:int -> Order.search
