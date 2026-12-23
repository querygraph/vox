A type that only its own file can see

  $ . ../test.sh
  $ check morning.ml --using alarm.ml
  Both AnTT kernels checked 10 claims without axioms.
  alarm.ml
       4  real  safety by Vox
       6  kept  safety by Vox
       7  still  safety by Vox
       8  on_dial  safety by Vox
      10  at  contract by Vox, rule for callers by Vox
      11  snooze  contract by Vox, rule for callers by Vox
      12  hour  contract by Vox, rule for callers by Vox
  at ensures kept
  snooze requires real ensures still
  hour requires real ensures on_dial
  Both AnTT kernels checked 2 claims without axioms.
  morning.ml
       1  ring  safety by Vox
       4  share  safety by Vox
  Relies on the rules of Alarm.at, Alarm.hour, Alarm.snooze. Each library has its own proof.
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ run main alarm.ml 'morning.ml --using alarm.ml'
  It rings after 7

Without the rule, nothing says that a time is real. Vox can't write such a time down in another file.

  $ echo 'let ring time = Alarm.hour time' > lazy.ml
  $ vox diagnose lazy.ml --using alarm.ml --run
  lazy.ml:1:17: V110 ring with time = 1440 fails because the call to Alarm.hour requires Alarm.real(1440). A type here is abstract, so maybe no program makes this value. If so, say which values are right with [@@vox.requires]. Vox can only run a function that another file can call with this value.
  [1]
  $ echo 'let ring time = if Alarm.real time then Alarm.hour time else 0' > lazy.ml
  $ check lazy.ml --using alarm.ml
  Reused local evidence for 10 claims checked by both AnTT kernels without axioms.
  alarm.ml
       4  real  safety by Vox
       6  kept  safety by Vox
       7  still  safety by Vox
       8  on_dial  safety by Vox
      10  at  contract by Vox, rule for callers by Vox
      11  snooze  contract by Vox, rule for callers by Vox
      12  hour  contract by Vox, rule for callers by Vox
  at ensures kept
  snooze requires real ensures still
  hour requires real ensures on_dial
  Both AnTT kernels checked 1 claim without axioms.
  lazy.ml
       1  ring  safety by Vox
  Relies on the rules of Alarm.hour. Each library has its own proof.
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ printf 'let real time = Alarm.real time\nlet ring time = Alarm.hour time\n[@@vox.requires real]\n' > lazy.ml
  $ check lazy.ml --using alarm.ml | tail -6
  Both AnTT kernels checked 2 claims without axioms.
  lazy.ml
       1  real  safety by Vox
       2  ring  contract by Vox
  Relies on the rules of Alarm.hour. Each library has its own proof.
  ring requires real
  $ edit alarm.mli ' [@@vox.requires real] [@@vox.ensures on_dial]' ' [@@vox.ensures on_dial]'
  $ check alarm.ml
  alarm.ml:12:17: V110 hour with time = 1440 fails because the result violates on_dial(1440, 24). A type here is abstract, so maybe no program makes this value. If so, say which values are right with [@@vox.requires].
  The model found a counterexample. To test trusted code locally, run
    vox diagnose alarm.ml --run
  [1]
  $ restore alarm.mli

A record with a type that the signature doesn't mention, and a list

  $ cat > stack.ml <<'EOF'
  > type color = Red | Blue
  > type item = { size : int; color : color }
  > type kind = Big | Small
  > type t = { items : item list; count : int }
  > type log = (int * color) list
  > let empty = { items = []; count = 0 }
  > let start () = empty
  > let push s n =
  >   if s.count < 100 then { items = { size = n; color = Red } :: s.items; count = s.count + 1 } else s
  > let kind s = if s.count > 5 then Big else Small
  > let log s = List.map (fun item -> (item.size, item.color)) s.items
  > let length (l : log) = List.length l
  > EOF
  $ cat > stack.mli <<'EOF'
  > type kind = Big | Small
  > type t
  > type log
  > val start : unit -> t
  > val push : t -> int -> t
  > val kind : t -> kind
  > val log : t -> log
  > val length : log -> int
  > EOF
  $ cat > pile.ml <<'EOF'
  > let two a b = Stack.push (Stack.push (Stack.start ()) a) b
  > let big s = match Stack.kind s with Stack.Big -> true | Small -> false
  > type held = { stack : Stack.t; limit : int }
  > let room held = max 0 held.limit - Stack.length (Stack.log held.stack)
  > EOF
  $ check stack.ml
  Both AnTT kernels checked 4 claims without axioms.
  stack.ml
       7  start  no direct claim
       8  push  safety by Vox
      10  kind  no direct claim
      11  log  no direct claim
      12  length  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ check pile.ml --using stack.ml
  Both AnTT kernels checked 4 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  stack.ml
       7  start  no direct claim
       8  push  safety by Vox
      10  kind  no direct claim
      11  log  no direct claim
      12  length  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  Both AnTT kernels checked 2 claims without axioms.
  pile.ml
       1  two  safety by Vox
       2  big  no direct claim
       4  room  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].

A module that hides its type from the rest of the file

  $ cat > inside.ml <<'EOF'
  > module A : sig type t val make : int -> t val get : t -> int end = struct
  >   type t = int
  >   let make n = n
  >   let get t = 10 / t
  > end
  > EOF
  $ vox diagnose inside.ml --run
  inside.ml:4:15: V110 A.get with t = 0 fails because dividing 10 by zero raises Division_by_zero. A type here is abstract, so maybe no program makes this value. If so, say which values are right with [@@vox.requires]. Vox can only run a function that another file can call with this value.
  [1]

A private type

  $ echo 'type t = int let ok (_ : int) t = t > 0 let make n = if n > 0 then n else 1' > size.ml
  $ echo 'type t = private int val ok : int -> t -> bool val make : int -> t [@@vox.ensures ok]' > size.mli
  $ check size.ml
  Both AnTT kernels checked 2 claims without axioms.
  size.ml
       1  ok  safety by Vox
       1  make  contract by Vox
  make ensures ok

A list from one file to another

  $ printf 'let make x = [x; x / 2]\nlet half l = List.length l / 2\n' > box.ml
  $ printf "val make : int -> int list\nval half : 'a list -> int\n" > box.mli
  $ echo 'let f (x : int) = Box.half (Box.make x)' > other.ml
  $ check other.ml --using box.ml
  Both AnTT kernels checked 4 claims without axioms.
  box.ml
       1  make  safety by Vox
       2  half  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  Both AnTT kernels checked 1 claim without axioms.
  other.ml
       1  f  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
