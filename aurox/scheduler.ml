(** The scheduler owns partitioning. A callback gets exclusive scratch
    and a half-open interval into the shared immutable input. Results
    are returned in interval order, or the first exception is raised. *)
module type S = sig
  val map_ranges :
    jobs:int -> grain:int -> int -> (int -> int -> 'a) -> 'a iarray
end

let map ?pool ~jobs ~grain length f =
  let count = Parallel.chunks ~grain length in
  Parallel.init ?pool ~jobs ~grain:1 count (fun k ->
    let #(lo,hi) = Parallel.range ~grain length k in
    f lo hi)

module Fresh : S = struct
  let map_ranges ~jobs ~grain length f = map ~jobs ~grain length f
end

module Pooled : S = struct
  let map_ranges ~jobs ~grain length f =
    Parallel.with_pool (fun pool -> map ~pool ~jobs ~grain length f)
end
