let freeze pool groups =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:8 (Iarray.length groups)
    (fun i -> Badge.suspend_all (Iarray.get groups i))

let review pool groups =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:8 (Iarray.length groups)
    (fun i -> Badge.closed (Iarray.get groups i))

let singles badges =
  Aurox.Parallel.init ~jobs:8 ~grain:8 (Iarray.length badges)
    (fun i -> Badge.blocked (Iarray.get badges i))
