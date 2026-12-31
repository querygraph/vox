A program may use a name that AnTT keeps for itself, or one that Vox spells in its own way. No such
file may end in an error of a tool.

  $ only() { vox check "$1" 2>&1 | grep -v '^Assumes \|^Proof directory \|^ *Link directory '; }

A type of the program has a constructor that an option has too. Both are used side by side.

  $ cat > kinds.ml <<'END'
  > type t = None | Other
  > let other x = match x with None -> Other | Other -> None
  > let back x = other (other x) = x [@@vox.check]
  > let pick (x : t) (y : int option) = match x, y with None, Some n -> n | _ -> 0
  > let zero y = pick Other y = 0 [@@vox.check]
  > END
  $ only kinds.ml
  Both AnTT kernels checked 3 claims without axioms.
  kinds.ml
       2  other  no direct claim
       3  back  property by Vox
       4  pick  safety by Vox
       5  zero  property by Vox

Vox still tells the two apart when a property is false.

  $ cat > apart.ml <<'END'
  > type t = None | Other
  > let pick (x : t) (y : int option) = match x, y with None, Some n -> n | _ -> 0
  > let zero y = pick None y = 0 [@@vox.check]
  > END
  $ vox diagnose apart.ml --run
  apart.ml:3:14: V110 zero with y = Some (-1) fails because the checked property returns false. Native call produced false.
  [1]

With a rule, and with a wrong result for the constructor of that name

  $ cat > rule.ml <<'END'
  > type t = None | Other
  > let small (_ : t) n = 0 <= n && n < 100
  > let grown (_ : t) (n : int) r = n <= r
  > let weight x n = match x with None -> n | Other -> n + 1 [@@vox.requires small] [@@vox.ensures grown]
  > END
  $ only rule.ml
  Both AnTT kernels checked 3 claims without axioms.
  rule.ml
       2  small  safety by Vox
       3  grown  safety by Vox
       4  weight  contract by Vox
  weight requires small ensures grown
  $ sed 's/None -> n | Other -> n + 1/None -> n - 1 | Other -> n/' rule.ml > less.ml
  $ vox check less.ml 2>&1 | head -1
  less.ml:4:18: V110 weight with x = None, n = 0 fails because the result violates grown(None, 0, -1).

In a library, for the file that uses it

  $ cat > kind.ml <<'END'
  > type t = None | Other
  > let other x = match x with None -> Other | Other -> None
  > END
  $ printf 'type t = None | Other\nval other : t -> t\n' > kind.mli
  $ cat > user.ml <<'END'
  > let back x = Kind.other (Kind.other x) = x [@@vox.check]
  > let pick (x : Kind.t) (y : int option) = match x, y with Kind.None, Some n -> n | _ -> 0
  > let zero y = pick Kind.Other y = 0 [@@vox.check]
  > END
  $ vox check user.ml --using kind.ml 2>&1 | grep -v '^Assumes \|^Proof directory \|^ *Link directory '
  Both AnTT kernels checked 3 claims without axioms.
  user.ml
       1  back  property by Vox
       2  pick  safety by Vox
       3  zero  property by Vox

A type that is written like an option

  $ cat > maybe.ml <<'END'
  > type 'a t = None | Some of 'a
  > let get x d = match x with None -> d | Some v -> v
  > let same (x : int) = get (Some x) 0 = x [@@vox.check]
  > END
  $ only maybe.ml
  Both AnTT kernels checked 2 claims without axioms.
  maybe.ml
       2  get  safety by Vox
       3  same  property by Vox
  $ echo 'let wrong (x : int) (d : int) = get (Some x) d = d [@@vox.check]' >> maybe.ml
  $ vox diagnose maybe.ml --run
  maybe.ml:4:33: V110 wrong with x = 0, d = 1 fails because the checked property returns false. Native call produced false.
  [1]

A word of AnTT as a constructor

  $ cat > sorts.ml <<'END'
  > type t = Type | Other
  > let flip x = match x with Type -> Other | Other -> Type
  > let back x = flip (flip x) = x [@@vox.check]
  > END
  $ only sorts.ml
  Both AnTT kernels checked 1 claim without axioms.
  sorts.ml
       2  flip  no direct claim
       3  back  property by Vox

A function can't have such a word as its name, and neither can a type. Vox says so.

  $ for word in abbrev axiom coe com data deriving elim fcoe hcom infix infixl infixr mutual package pub record ruleset tcoe unfold unfoldable unfolding use where; do
  >   echo "let $word x = if x < 100 then x + 1 else x" > word.ml
  >   vox check word.ml 2>&1 | head -1
  > done
  word.ml:1:1: V201 choose another name for abbrev, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for axiom, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for coe, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for com, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for data, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for deriving, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for elim, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for fcoe, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for hcom, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for infix, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for infixl, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for infixr, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for mutual, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for package, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for pub, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for record, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for ruleset, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for tcoe, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for unfold, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for unfoldable, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for unfolding, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for use, because AnTT keeps this word for itself
  word.ml:1:1: V201 choose another name for where, because AnTT keeps this word for itself
  $ echo 'type record = A | B let flip x = match x with A -> B | B -> A' > word.ml
  $ vox check word.ml 2>&1 | head -1
  word.ml:1:1: V201 choose another name for record, because AnTT keeps this word for itself

As the name of an argument or of a field, the same words are fine.

  $ cat > fields.ml <<'END'
  > type r = { data : int; use : int }
  > let small n = -100 < n && n < 100
  > let sum r where = if small r.data && small r.use && small where then r.data + r.use + where else 0
  > END
  $ only fields.ml
  Both AnTT kernels checked 2 claims without axioms.
  fields.ml
       2  small  safety by Vox
       3  sum  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
