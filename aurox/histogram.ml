(** One private table per range. The coordinator sees only finished
    tables and is the sole writer of the result. *)
module Make (Schedule : Scheduler.S) = struct
  let count ~jobs ~grain input =
    let partial lo hi =
      (* A third-party scheduler can pass any two ints. Check the whole
         range once. A byte then indexes exactly one of the 256 bins. *)
      if lo < 0 || hi < lo || hi > String.length input then
        invalid_arg "Aurox.Histogram: invalid range";
      let bins = Array.make 256 0 in
      let byte i = Char.code (String.unsafe_get input i) in
      let add key =
        Array.unsafe_set bins key (Array.unsafe_get bins key + 1) in
      (* Every full group ends at or before hi. Reading its four keys
         first is safe even if they all name the same counter. *)
      let groups = (hi - lo) / 4 in
      for j = 0 to groups - 1 do
        let i = lo + 4 * j in
        let a = byte i and b = byte (i + 1)
        and c = byte (i + 2) and d = byte (i + 3) in
        add a; add b; add c; add d
      done;
      for i = lo + 4 * groups to hi - 1 do add (byte i) done;
      bins in
    let parts = Schedule.map_ranges ~jobs ~grain (String.length input) partial in
    let result = Array.make 256 0 in
    Iarray.iter (fun bins ->
      for key = 0 to 255 do
        result.(key) <- result.(key) + bins.(key)
      done) parts;
    Iarray.of_array result
end

module Fresh = Make (Scheduler.Fresh)
module Pooled = Make (Scheduler.Pooled)

(** Count one input on an existing pool. Only the workers survive
    across calls. Each range still starts with an empty table. *)
let count_with_pool ~pool ~jobs ~grain input =
  let module Count = Make (struct
    let map_ranges ~jobs ~grain length f =
      Scheduler.map ~pool ~jobs ~grain length f
  end) in
  Count.count ~jobs ~grain input
