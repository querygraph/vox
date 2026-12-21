open Duals

let label = function None -> "?" | Some s -> s

let rec show = function
  | Send x -> "send " ^ label x
  | Receive x -> "receive " ^ label x
  | Choose (l, r) -> "choose (" ^ show l ^ ", " ^ show r ^ ")"
  | Offer (l, r) -> "offer (" ^ show l ^ ", " ^ show r ^ ")"

let () =
  let ask = Choose (Send (Some "url"), Receive (Some "page")) in
  let plans = [: ask; Receive None :] in
  Aurox.Parallel.with_pool (fun pool ->
    let others = partners pool plans in
    Iarray.iter (fun p -> print_endline (show p)) others;
    assert (Iarray.for_all Fun.id (validate pool plans));
    assert (partners pool others = plans))
