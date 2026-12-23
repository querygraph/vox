(** AnTT proofs from the arithmetic search. *)

(** A proof would have to repeat one inequality this many times. *)
exception Large of Z.t

(** [derive ~anchors ~positive ~limit facts goal] proves the goal, or a contradiction if
    there is none. [anchors] are the values of the names that this machine fixes. They are
    used only if the goal doesn't hold on every machine. [positive] proves that a sum of
    signed anchors is more than zero. *)
val derive :
  anchors:(string * Z.t) list -> positive:((string * int) list -> Text.tree) -> limit:int ->
  Order.search
