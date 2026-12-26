(** Exact linear feasibility with an explanation that can be checked.

    Bounds are numbered from 0, and so are the unknowns. Each unknown is a free
    integer. The search works in exact rationals, so nothing can overflow. *)

(** [constant + sum (weight * unknown) >= 0], with each unknown at most once. *)
type bound = { constant : Z.t; terms : (int * Z.t) list }

type answer =
  | Contradiction of (int * Z.t) list
      (** Positive multipliers of bounds, in order, whose sum is a negative constant. *)
  | Point of Z.t array  (** An integer for every unknown that satisfies every bound. *)
  | Unknown
      (** The bounds have a rational solution. No integer solution was found, or none was asked for. *)

(** Rational values that satisfy every bound, or the multipliers of a [Contradiction]. *)
val solve : unknowns:int -> bound array -> (Q.t array, (int * Z.t) list) result

(** [sizes] asks for a point as well, preferring one where the sum of these unknowns is small.
    An unknown may be listed more than once. *)
val search : unknowns:int -> ?sizes:int list -> bound array -> answer
