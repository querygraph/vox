(* A view is a freshly allocated cell. Its contents are written only by
   its constructor. Physical identity, including for equal values, is
   the publication token. Only the outer cell can be updated. *)
type 'a view = 'a Atomic.t
type 'a t = 'a view Atomic.t

let create value = Atomic.make (Atomic.make value)
let acquire store = Atomic.get store
let read view = Atomic.get view
let publish store ~seen value =
  Atomic.compare_and_set store seen (Atomic.make value)
