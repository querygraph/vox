(** Inequalities known on one path through a program, and the AnTT proofs that follow. *)

type fact = { left : Term.t; right : Term.t; proof : string }

type t

(** What to try when following the facts one after another isn't enough: a proof of the
    given inequality, or of a contradiction if there is none. *)
type search = fact list -> (Term.t * Term.t) option -> string option

val make : ?search:search -> fact list -> t
val extend : t -> fact list -> t
val facts : t -> fact list

(** A proof that the first term is at most the second. *)
val prove : t -> Term.t -> Term.t -> string option

(** A proof of anything at all, when the facts disagree with each other. *)
val contradiction : t -> string option

(** The least known [d] with [y <= x + d] for two bases, or [None]. Nothing is known when
    the facts disagree. *)
val distance : t -> string -> string -> int option

(** [Machine.before] over all of these proofs in turn. *)
val compose : string list -> string option
