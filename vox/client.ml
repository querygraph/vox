(* Both callers have the same callback proof. The pooled one can only
   obtain a dispatcher from the checked Parallel.with_pool binding. *)
open Protocol

let indices pool =
  init ~pool ~jobs:(var "jobs") ~grain:(var "grain") ~length:(var "n")
    (explain "expected pure index callback" (event "identity" (fn [bind "index"] (var "index"))))

let inspect structure =
  let caller name body =
    let _,uid,impl = Frontend.exported structure name in
    check uid (labelled_fn
      [named "jobs" (bind "jobs");named "grain" (bind "grain");plain (bind "n")] body) impl in
  let fresh = caller "indices" (indices none) in
  let pooled = caller "pooled_indices" (app (core "Parallel.with_pool")
    [fn [bind "pool"] (indices (explain "unproved custom dispatcher" (some (var "pool"))))]) in
  `Assoc ["fresh",fresh;"pooled",pooled]
