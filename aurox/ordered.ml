(** [filter_map ~jobs ~grain ~limit f rows] returns up to [limit]
    results of [f], skipping [None] in input order. [limit] must be
    nonnegative. Even a zero limit runs the callbacks. As for
    [Parallel.init], the exception at the least failing index wins.
    The same callback and pool requirements apply. *)
let filter_map ?pool ~jobs ~grain ~limit f rows =
  if limit < 0 then invalid_arg "Aurox.Ordered.filter_map: negative limit";
  let n = Iarray.length rows in
  let decide i = f (Iarray.get rows i) in
  (* The reader accepts the initializer's immutable array and the
     workers' private arrays. After publication neither can change. *)
  let gather length get parts =
    let rec collect k i left rev =
      if left = 0 || k = Iarray.length parts then List.rev rev
      else
        let part = Iarray.get parts k in
        if i = length part then collect (k + 1) 0 left rev
        else match get part i with
          | None -> collect k (i + 1) left rev
          | Some x -> collect k (i + 1) (left - 1) (x :: rev) in
    collect 0 0 limit [] in
  (* The first [size] hits already exclude every later one in this
     interval. A failure at any later index still counts. Both
     destinations receive only present hits, in increasing order.
     Passing [dest] separately avoids allocating a setter per range. *)
  let visit lo hi size dest keep =
    let kept = ref 0 and failure = ref None in
    for i = lo to hi - 1 do
      let hit =
        try decide i with ex ->
          if Option.is_none !failure then failure := Some ex;
          None in
      if !kept < size && Option.is_some hit then begin
        keep dest !kept hit;
        incr kept
      end
    done;
    match !failure with None -> () | Some ex -> raise ex in
  (* One domain can build the list directly. Send invalid arguments
     through the scheduler's checks. One row per worker slot needs
     no private buffer. *)
  if min jobs Parallel.capacity = 1 && grain > 0 then begin
    let rev = ref [] in
    visit 0 n limit rev (fun acc _ hit -> acc := Option.get hit :: !acc);
    List.rev !rev
  end
  else if grain = 1 then
    let flat = Parallel.init ?pool ~jobs ~grain n decide in
    gather Iarray.length Iarray.get [: flat :]
  else
    let scan lo hi =
      let size = min limit (hi - lo) in
      let part = Array.make size None in
      visit lo hi size part Array.set;
      part in
    let parts = Scheduler.map ?pool ~jobs ~grain n scan in
    gather Array.length Array.get parts
