(* The task that holds this runs. *)
let turn = Mutex.create ()
let active = ref false

let waiting f =
  if not !active then f ()
  else begin
    Mutex.unlock turn;
    Fun.protect ~finally:(fun () -> Mutex.lock turn) f
  end

let map ~at_once f items =
  if at_once < 1 then invalid_arg "Tasks.map";
  let items = Array.of_list items in
  let results = Array.map (fun _ -> None) items in
  if at_once = 1 || Array.length items < 2 || !active then List.map f (Array.to_list items)
  else begin
    let next = ref 0 and failure = ref None in
    let failed i error =
      let trace = Printexc.get_raw_backtrace () in
      match !failure with
      | Some (first, _, _) when first < i -> ()
      | _ -> failure := Some (i, error, trace) in
    let rec work () =
      if Option.is_none !failure && !next < Array.length items then begin
        let i = !next in
        incr next;
        (match f items.(i) with
         | result -> results.(i) <- Some result
         | exception error -> failed i error);
        work ()
      end in
    active := true;
    Mutex.lock turn;
    let worker _ = Thread.create (fun () -> Mutex.lock turn; Fun.protect ~finally:(fun () -> Mutex.unlock turn) work) () in
    let threads = List.init (min at_once (Array.length items)) worker in
    Mutex.unlock turn;
    List.iter Thread.join threads;
    active := false;
    match !failure with
    | Some (_, error, trace) -> Printexc.raise_with_backtrace error trace
    | None -> List.map Option.get (Array.to_list results)
  end

type 'a state = New | Running | Done of 'a | Failed of exn

let changed = Condition.create ()

let once f =
  let state = ref New in
  let rec get () =
    match !state with
    | Done value -> value
    | Failed error -> raise error
    | Running -> Condition.wait changed turn; get ()
    | New ->
      state := Running;
      state := (match f () with value -> Done value | exception error -> Failed error);
      Condition.broadcast changed;
      get () in
  get
