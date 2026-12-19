(** One private table per range. The coordinator sees only finished
    tables and is the sole writer of the result. *)
module Make (Schedule : Scheduler.S) = struct
  let count ~jobs ~grain input =
    let partial lo hi =
      let bins = Array.make 256 0 in
      for i = lo to hi - 1 do
        let key = Char.code input.[i] in
        bins.(key) <- bins.(key) + 1
      done;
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
