Exceptions that are never raised.

  $ . ../test.sh
  $ check rota.ml
  Both AnTT kernels checked 4 claims without axioms.
  rota.ml
       7  staffed  safety by Vox
       9  opener  contract by Vox
      12  hours  safety by Vox
      15  shift  safety by Vox
  opener requires staffed
  $ run main rota.ml
  Ines
  6 hours on day 12
  $ cp tests/native.ml native.ml
  $ run native rota.ml
  21 rotas and 1003 days

A rota that may be empty, and a week that is too long

  $ edit rota.ml '
  > [@@vox.requires staffed]' ''
  $ vox diagnose rota.ml --run
  rota.ml:9:41: V110 opener with rota = [] fails because it raises Closed. Native call produced Closed.
  [1]
  $ restore rota.ml
  $ edit rota.ml 'if staffed rota then (opener rota).hours else 0' '(opener rota).hours'
  $ vox diagnose rota.ml --run
  rota.ml:12:18: V110 hours with rota = [] fails because the call to opener requires staffed([]). Native test staffed returned false. Native call produced Closed.
  [1]
  $ restore rota.ml
  $ edit rota.ml 'day mod 7' 'day mod 8'
  $ vox diagnose rota.ml --run
  rota.ml:21:12: V110 shift with day = 7 fails because it raises Failure. Native call produced Failure.
  [1]
  $ restore rota.ml

Each way to raise one

  $ cat > ways.ml <<'EOF'
  > exception Bad of int
  > let some l = match l with [] -> false | _ :: _ -> true
  > let head l = List.hd l [@@vox.requires some]
  > let tail l = List.tl l [@@vox.requires some]
  > let first l = match l with [] -> invalid_arg "first" | x :: _ -> x [@@vox.requires some]
  > let next l = match l with [] -> raise_notrace Not_found | _ -> tail l [@@vox.requires some]
  > let small n = n < 100
  > let twice n = if n >= 100 then raise (Bad n) else if n < 0 then 0 else n * 2 [@@vox.requires small]
  > let point (o : (int * bool) option) = match o with None -> (0, true) | Some _ -> Option.get o
  > EOF
  $ check ways.ml
  Both AnTT kernels checked 8 claims without axioms.
  ways.ml
       2  some  safety by Vox
       3  head  contract by Vox
       4  tail  contract by Vox
       5  first  contract by Vox
       6  next  contract by Vox
       7  small  safety by Vox
       8  twice  contract by Vox
       9  point  safety by Vox
  head requires some
  tail requires some
  first requires some
  next requires some
  twice requires small

  $ try() { echo "$1" > tried.ml; vox diagnose tried.ml --run; }
  $ try 'let f (l : int list) = List.hd l'
  tried.ml:1:24: V110 f with l = [] fails because it raises Failure. Native call produced Failure.
  [1]
  $ try 'let f (l : int list) = List.tl l'
  tried.ml:1:24: V110 f with l = [] fails because it raises Failure. Native call produced Failure.
  [1]
  $ try 'let f x = if x < 0 then invalid_arg "negative" else x'
  tried.ml:1:25: V110 f with x = -1 fails because it raises Invalid_argument. Native call produced Invalid_argument "negative".
  [1]
  $ try 'let f x = if x < 0 then failwith "negative" else x'
  tried.ml:1:25: V110 f with x = -1 fails because it raises Failure. Native call produced Failure.
  [1]
  $ try 'exception Bad of int let f x = if x > 5 then raise (Bad x) else x'
  tried.ml:1:46: V110 f with x = 6 fails because it raises Bad. Native call produced Bad.
  [1]
  $ try 'let f x = if x > 5 then raise Exit else x'
  tried.ml:1:25: V110 f with x = 6 fails because it raises Exit. Native call produced Exit.
  [1]
  $ try 'type t = Red | Green let f c = match c with Red -> Green | Green -> raise_notrace Not_found'
  tried.ml:1:69: V110 f with c = Green fails because it raises Not_found. Native call produced Not_found.
  [1]
  $ try 'let f x = 1 + (if x = 7 then raise Stack_overflow else 1)'
  tried.ml:1:30: V110 f with x = 7 fails because it raises Stack_overflow. Native call produced Stack_overflow.
  [1]
  $ try 'let f e : int = raise e'
  tried.ml:1:7: V201 unsupported type exn in a pure module
  [1]
