(** An integer expression in generated AnTT.

    Two opposite steps cancel mathematically, but AnTT needs a path to carry an
    inequality across them. So a term keeps every step of its spelling. *)

type t = private {
  base : string;
  steps : string;  (** ['+'] for a successor and ['-'] for a predecessor, innermost first. *)
  parts : (op * t * t) option;  (** How [base] was made, for the arithmetic search. *)
}

and op = Plus | Minus

val atom : string -> t
val zero : t

(** The base of {!zero}, and that of the unit used in sums. *)
val origin : string

val one : string
val offset : t -> int
val shift : int -> t -> t

(** Add steps as they are spelled. *)
val extend : string -> t -> t

(** Drop all the steps after the first [n]. *)
val keep : int -> t -> t

val combine : op -> t -> t -> t

(** Terms are equal if they are spelled the same. *)
val equal : t -> t -> bool

val show : t -> string

(** The steps that move by an amount in one direction. *)
val steps : int -> string

(** The unknowns with their signs and the sum of the constants, from left to right. *)
val linear : t -> int * (string * int) list
