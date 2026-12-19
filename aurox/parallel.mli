(** Initialize immutable arrays in parallel. *)

type pool
(** An abstract handle to workers owned by one coordinator. *)

val capacity : int
(** Upper bound on the number of domains in one batch, including
    the caller. The scheduler reads [LEANOX_MAX_DOMAINS] once at
    startup and respects the runtime's recommendation. *)

val with_pool : (pool -> 'a) -> 'a
(** [with_pool use] starts workers on demand and reuses them across
    consecutive batches. It joins them before returning or propagating
    an exception. Use the handle only in [use], on the calling domain,
    with one active batch at a time. *)

val init :
  ?pool:pool -> jobs:int -> grain:int -> int -> (int -> 'a) -> 'a iarray
(** [init ~jobs ~grain n f] produces the same ordered values as
    [Iarray.init n f], or raises the exception at the least failing index.
    A worker may evaluate [f] at a later index even after a failure.
    [f] must terminate, read only immutable shared data, and own any
    scratch space until it returns. Backtraces and execution order are
    outside the contract. Omit [pool] to use fresh domains. [jobs]
    includes the calling domain. Both [jobs] and [grain] must be positive
    and [n] must be between zero and [Sys.max_array_length], inclusive. *)

val chunks : grain:int -> int -> int
(** [chunks ~grain n] is the number of ranges for the same valid inputs. *)

val range : grain:int -> int -> int -> #(int * int)
(** [range ~grain n k] returns the half-open interval for chunk [k].
    Requires [0 <= k < chunks ~grain n]. *)
