(** [map_ranges ~jobs ~grain n f] visits consecutive disjoint ranges
    covering [0,n). Each call to [f lo hi] owns its private state until
    return. The array of results is in increasing [lo] order. Requires
    positive [jobs] and [grain] and [0 <= n <= Sys.max_array_length]. *)
module type S = sig
  val map_ranges :
    jobs:int -> grain:int -> int -> (int -> int -> 'a) -> 'a iarray
end

module Fresh : S
module Pooled : S

val map :
  ?pool:Parallel.pool ->
  jobs:int -> grain:int -> int -> (int -> int -> 'a) -> 'a iarray
(** The same ordered range map with caller-owned workers. The pool,
    when supplied, must be active on its coordinator. *)
