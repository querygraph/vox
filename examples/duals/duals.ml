type 'a plan =
  | Send of 'a option
  | Receive of 'a option
  | Choose of 'a plan * 'a plan
  | Offer of 'a plan * 'a plan

let rec peer = function
  | Send label -> Receive label
  | Receive label -> Send label
  | Choose (l, r) -> Offer (peer l, peer r)
  | Offer (l, r) -> Choose (peer l, peer r)

let rec fits p q =
  match p with
  | Send _ -> (match q with Receive _ -> true | _ -> false)
  | Receive _ -> (match q with Send _ -> true | _ -> false)
  | Choose (l, r) ->
      (match q with Offer (a, b) -> fits l a && fits r b | _ -> false)
  | Offer (l, r) ->
      (match q with Choose (a, b) -> fits l a && fits r b | _ -> false)

let compatible p = fits p (peer p)

let partners pool plans =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:16 (Iarray.length plans)
    (fun i -> peer (Iarray.get plans i))

let validate pool plans =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:16 (Iarray.length plans)
    (fun i -> compatible (Iarray.get plans i))
