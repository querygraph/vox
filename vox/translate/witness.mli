(** Values for the integers on a path that satisfy everything known there. *)

type t

(** The value of each name, in the same order. The names in [anchors] have a value of their own. *)
val make : anchors:(string * Z.t) list -> string list -> Q.t array -> t

(** The same values, unless one of these names has since got a value of its own. *)
val current : anchors:(string * Z.t) list -> t -> t option

(** The same values, and more for new names, so that also [a <= b]. It is [None] if these values
    don't allow that, although others may. *)
val at_most : t -> Term.t -> Term.t -> t option
