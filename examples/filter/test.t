A property that another one needs

  $ . ../test.sh
  $ check filter.ml
  Both AnTT kernels checked 2 claims without axioms.
  filter.ml
       9  matches  no direct claim
      18  compile  no direct claim
      24  next  no direct claim
      32  run  no direct claim
      38  in_turn  property by Vox
      42  correct  property by Vox
  $ run main filter.ml
  4 steps: true false

A compiler that forgets a step, or puts one too early

  $ try() { edit filter.ml "$1" "$2"; vox diagnose filter.ml --run; restore filter.ml; }
  $ try 'compile f @ [ Flip ]' 'compile f'
  filter.ml:42:1: V110 Filter.correct ({ Filter.unread = true; Filter.starred = false } : Filter.mail) (Filter.Not Filter.Starred) [] returned false. The property requires true.
  $ try 'compile f @ compile g @ [ Join ]' 'compile f @ [ Join ] @ compile g'
  filter.ml:42:1: V110 Filter.correct ({ Filter.unread = true; Filter.starred = true } : Filter.mail) (Filter.Both (Filter.Unread, Filter.Unread)) [] returned false. The property requires true.

Without the first property the second one is still true, but Vox can't prove it

  $ edit filter.ml '(run mail first stack)
  > [@@vox.check]' '(run mail first stack)'
  $ check filter.ml
  filter.ml:43:1: V302 AnTT could not prove correct (Make_mail false false) (Not v₁x₀) [] ≡ true. RewriteNoOccurrence: in `equation₀correct`: `simp` found no instance of an equation of the list in the goal `left₀correct (Make_mail false false) (Not v₁x₀) [] ≡ right₀correct (Make_mail false false) (Not v₁x₀) []`. Run vox model filter.ml --goal correct for the full goal.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose filter.ml --run
  [1]
  $ restore filter.ml

The functions of the library

  $ cat > lists.ml <<'EOF'
  > let onto (a : bool list) b = List.rev_append a b = List.rev a @ b [@@vox.check]
  > let turned (a : bool list) b = List.rev (a @ b) = List.rev b @ List.rev a [@@vox.check]
  > let twice (a : bool list) = List.rev (List.rev a) = a [@@vox.check]
  > let parts (a : bool list) b = List.map not (a @ b) = List.map not a @ List.map not b [@@vox.check]
  > let either (a : bool list) = List.map not (List.rev a) = List.rev (List.map not a) [@@vox.check]
  > EOF
  $ check lists.ml
  Both AnTT kernels checked 5 claims without axioms.
  lists.ml
       1  onto  property by Vox
       2  turned  property by Vox
       3  twice  property by Vox
       4  parts  property by Vox
       5  either  property by Vox

A sum can be swapped. Such a rule could go on for ever, so Vox uses it last.

  $ cat > nat.ml <<'EOF'
  > type nat = Zero | Next of nat
  > let rec add a b = match a with Zero -> b | Next a -> Next (add a b)
  > let rec times a b = match a with Zero -> Zero | Next a -> add b (times a b)
  > let zero a = add a Zero = a [@@vox.check]
  > let next a b = add a (Next b) = Next (add a b) [@@vox.check]
  > let swap a b = add a b = add b a [@@vox.check]
  > let assoc a b c = add (add a b) c = add a (add b c) [@@vox.check]
  > let share a b c = times (add a b) c = add (times a c) (times b c) [@@vox.check]
  > EOF
  $ check nat.ml
  Both AnTT kernels checked 5 claims without axioms.
  nat.ml
       2  add  no direct claim
       3  times  no direct claim
       4  zero  property by Vox
       5  next  property by Vox
       6  swap  property by Vox
       7  assoc  property by Vox
       8  share  property by Vox

An equation the other way round, properties without one, and `=` between answers

  $ cat > bits.ml <<'EOF'
  > type bit = Zero | One
  > let flip = function Zero -> One | One -> Zero
  > let rec append a b = match a with [] -> b | x :: rest -> x :: append rest b
  > let rec ones = function [] -> true | x :: rest -> x = One && ones rest
  > let rec even = function [] -> true | _ :: rest -> not (even rest)
  > let nothing (a : bit list) = a = append a [] [@@vox.check]
  > let twice b = b = flip (flip b) [@@vox.check]
  > let all (a : bit list) = List.map flip (List.map flip a) = a [@@vox.check]
  > let both a b = ones (append a b) = (ones a && ones b) [@@vox.check]
  > let size (a : bit list) b = even (append a b) = (even a = even b) [@@vox.check]
  > EOF
  $ check bits.ml
  Both AnTT kernels checked 5 claims without axioms.
  bits.ml
       2  flip  no direct claim
       3  append  no direct claim
       4  ones  no direct claim
       5  even  no direct claim
       6  nothing  property by Vox
       7  twice  property by Vox
       8  all  property by Vox
       9  both  property by Vox
      10  size  property by Vox

A wrong property proves nothing, also if another one uses it

  $ cat > wrong.ml <<'EOF'
  > let swap (a : bool list) b = a @ b = b @ a [@@vox.check]
  > let turned (a : bool list) b = List.rev (a @ b) = List.rev a @ List.rev b [@@vox.check]
  > EOF
  $ vox check wrong.ml > /dev/null 2>&1
  [1]
  $ vox diagnose wrong.ml --run
  wrong.ml:1:1: V110 Wrong.swap [false] [true] returned false. The property requires true.
  [1]

Laws about `@` that nobody has to write

  $ check screen.ml
  Both AnTT kernels checked 3 claims without axioms.
  screen.ml
       5  fresh  no direct claim
       6  screen  no direct claim
       7  badge  no direct claim
      10  either_way  property by Vox
      15  in_parts  property by Vox
      18  same_badge  property by Vox
  $ edit screen.ml 'screen second @ screen first' 'screen first @ screen second'
  $ vox diagnose screen.ml --run
  screen.ml:15:1: V110 Screen.in_parts [({ Screen.unread = true; Screen.starred = false; Screen.folder = Screen.Inbox } : Screen.mail)] [({ Screen.unread = true; Screen.starred = true; Screen.folder = Screen.Archive } : Screen.mail)] returned false. The property requires true.
  [1]
  $ restore screen.ml
  $ edit screen.ml 'badge first || badge second' 'badge first && badge second'
  $ vox diagnose screen.ml --run
  screen.ml:18:1: V110 Screen.same_badge [({ Screen.unread = true; Screen.starred = true; Screen.folder = Screen.Inbox } : Screen.mail)] [] returned false. The property requires true.
  [1]

Generic functions, on lists with integers and next to arithmetic

  $ cat > lists.ml <<'EOF'
  > type item = { price : int; paid : bool }
  > let rec join a b = match a with [] -> b | x :: rest -> x :: join rest b
  > let rec back = function [] -> [] | x :: rest -> join (back rest) [ x ]
  > let clip (x : int) = if x > 100 then 100 else x
  > let same a (b : bool list) = join b a = b @ a [@@vox.check]
  > let twice (l : item list) = back (back l) = l [@@vox.check]
  > let clipped l = List.map clip (back l) = back (List.map clip l) [@@vox.check]
  > let any l = List.exists (fun (x : int) -> x > 7) (back l) = List.exists (fun x -> x > 7) l [@@vox.check]
  > EOF
  $ check lists.ml
  Both AnTT kernels checked 4 claims without axioms.
  lists.ml
       2  join  no direct claim
       3  back  no direct claim
       4  clip  no direct claim
       5  same  property by Vox
       6  twice  property by Vox
       7  clipped  property by Vox
       8  any  property by Vox
  $ cat > worst.ml <<'EOF'
  > type item = { price : int; paid : bool }
  > let larger (a : int) b = if a > b then a else b
  > let rec join a b = match a with [] -> b | x :: rest -> x :: join rest b
  > let rec worst l = match l with [] -> 0 | i :: rest -> larger i.price (worst rest)
  > let positive l = worst l >= 0 [@@vox.check]
  > let parts a b = worst (join a b) = larger (worst a) (worst b) [@@vox.check]
  > EOF
  $ check worst.ml
  Both AnTT kernels checked 5 claims without axioms.
  worst.ml
       2  larger  safety by Vox
       3  join  no direct claim
       4  worst  safety by Vox
       5  positive  property by Vox
       6  parts  property by Vox
  $ edit worst.ml 'larger (worst a) (worst b)' 'worst a'
  $ vox diagnose worst.ml --run
  worst.ml:6:17: V110 parts with a = [], b = [{ price = 1; paid = false }] fails because the checked property returns false. Native call produced false.
  [1]

A function that collects a list along the way does the same as a simple one

  $ check outbox.ml
  Both AnTT kernels checked 3 claims without axioms.
  outbox.ml
       4  waiting  no direct claim
      10  queue  no direct claim
      17  same  property by Vox
      18  in_parts  property by Vox
      20  backward  no direct claim
      21  there_and_back  property by Vox
  $ edit outbox.ml 'List.rev found' 'found'
  $ vox diagnose outbox.ml --run
  outbox.ml:17:1: V110 Outbox.same [({ Outbox.sent = false; Outbox.urgent = false } : Outbox.mail); ({ Outbox.sent = false; Outbox.urgent = true } : Outbox.mail)] returned false. The property requires true.
  [1]
  $ restore outbox.ml

It can have other arguments, also one that it doesn't use, and the module needs no [@]

  $ cat > along.ml <<'EOF'
  > type color = Red | Green | Blue
  > let fast key l =
  >   let rec go acc l key = match l with
  >     | [] -> acc
  >     | x :: rest -> if x = Red then go acc rest key else let y = Blue in go (x :: y :: acc) rest key in
  >   go [] l key
  > let rec turn (note : bool option) acc l = match l with [] -> acc | (x : color) :: rest -> turn note (x :: acc) rest
  > let twice note l = turn note [] (turn note [] l) = l [@@vox.check]
  > let rec slow l = match l with [] -> [] | x :: rest -> slow rest @ (if x = Red then [] else [ x; Blue ])
  > let same (key : bool option) l = fast key l = slow l [@@vox.check]
  > let start (note : bool option) acc l = turn note acc l = List.rev l @ acc [@@vox.check]
  > EOF
  $ check along.ml
  Both AnTT kernels checked 3 claims without axioms.
  along.ml
       2  fast  no direct claim
       7  turn  no direct claim
       8  twice  property by Vox
       9  slow  no direct claim
      10  same  property by Vox
      11  start  property by Vox

So does one that carries a truth value along

  $ cat > carry.ml <<'EOF'
  > type mail = { sent : bool; urgent : bool }
  > let any_urgent mails =
  >   let rec go found mails = match mails with [] -> found | mail :: rest -> go (found || mail.urgent) rest in
  >   go false mails
  > let same mails = any_urgent mails = List.exists (fun mail -> mail.urgent) mails [@@vox.check]
  > let in_parts a b = any_urgent (a @ b) = (any_urgent a || any_urgent b) [@@vox.check]
  > let all_sent (mails : mail list) = List.fold_left (fun ok mail -> ok && mail.sent) true mails
  > let same_too mails = all_sent mails = List.for_all (fun mail -> mail.sent) mails [@@vox.check]
  > let late limit (l : int list) =
  >   let rec go late l = match l with [] -> late | x :: rest -> go (if x > limit then true else late) rest in
  >   go false l
  > let same_late l = late 3 l = List.exists (fun x -> x > 3) l [@@vox.check]
  > EOF
  $ check carry.ml
  Both AnTT kernels checked 4 claims without axioms.
  carry.ml
       2  any_urgent  no direct claim
       5  same  property by Vox
       6  in_parts  property by Vox
       7  all_sent  no direct claim
       8  same_too  property by Vox
       9  late  no direct claim
      12  same_late  property by Vox
  $ edit carry.ml 'found || mail.urgent' 'mail.urgent'
  $ vox diagnose carry.ml --run
  carry.ml:5:1: V110 Carry.same [({ Carry.sent = false; Carry.urgent = true } : Carry.mail); ({ Carry.sent = false; Carry.urgent = false } : Carry.mail)] returned false. The property requires true.
  [1]

A test that has been answered isn't asked again, so filtering twice is the same as once

  $ cat > keep.ml <<'EOF'
  > type color = Red | Blue
  > let rec keep test l = match l with [] -> [] | x :: rest -> if test x then x :: keep test rest else keep test rest
  > let same test (l : color list) = keep test l = List.filter test l [@@vox.check]
  > let twice test (l : color list) = keep test (keep test l) = keep test l [@@vox.check]
  > EOF
  $ check keep.ml
  Both AnTT kernels checked 2 claims without axioms.
  keep.ml
       2  keep  no direct claim
       3  same  property by Vox
       4  twice  property by Vox
  keep assumes argument 1 is pure, total, deterministic.
  same assumes argument 1 is pure, total, deterministic.
  twice assumes argument 1 is pure, total, deterministic.
