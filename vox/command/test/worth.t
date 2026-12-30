`subst` of LeanOx's lib/level.ml puts levels in place of the parameters of a level. The result is worth what the
level is worth if each parameter has the worth of its level. `subst`, `positive` and `imax` are copied
without a change, and `maximum` without the shortcut that compares `base`. The properties say what `maximum`
and `imax` are worth. The proof about `subst` uses only that, without the cases of the two functions.

  $ cat > subst.ml <<'EOF'
  > type t = Zero | Param of string | Succ of t | Max of t * t | Imax of t * t
  > 
  > let rec positive = function
  >   | Succ _ -> true
  >   | Max (a,b) -> positive a || positive b
  >   | Imax (_,b) -> positive b
  >   | _ -> false
  > 
  > let maximum a b =
  >   if a = Zero || a = b then b else if b = Zero then a else
  >   match a,b with
  >   | _,Max (x,y) when x = a || y = a -> b
  >   | Max (x,y),_ when x = b || y = b -> a
  >   | _ -> Max (a,b)
  > 
  > let imax a b =
  >   if b = Zero || a = Zero || a = Succ Zero || a = b then b
  >   else if positive b then maximum a b else Imax (a,b)
  > 
  > type nat = O | S of nat
  > let some = function O -> false | S _ -> true
  > let rec value (name : string) = function [] -> O | (n, v) :: rest -> if n = name then v else value name rest
  > let rec larger a b = match a, b with O, n -> n | n, O -> n | S a, S b -> S (larger a b)
  > let rec worth l = function
  >   | Zero -> O
  >   | Param p -> value p l
  >   | Succ a -> S (worth l a)
  >   | Max (a, b) -> larger (worth l a) (worth l b)
  >   | Imax (a, b) -> (match worth l b with O -> O | S _ as n -> larger (worth l a) n)
  > let same a = larger a a = a [@@vox.check]
  > let right a = larger a O = a [@@vox.check]
  > let either a b = some (larger a b) = (some a || some b) [@@vox.check]
  > let above l a = not (positive a) || some (worth l a) [@@vox.check]
  > let into_left a b = larger a (larger a b) = larger a b [@@vox.check]
  > let into_right a b = larger a (larger b a) = larger b a [@@vox.check]
  > let from_left a b = larger (larger a b) a = larger a b [@@vox.check]
  > let from_right a b = larger (larger a b) b = larger a b [@@vox.check]
  > let maximum_right l a b = worth l (maximum a b) = larger (worth l a) (worth l b) [@@vox.check]
  > let imax_right l a b = worth l (imax a b) = (match worth l b with O -> O | S _ as n -> larger (worth l a) n) [@@vox.check]
  > let rec covers (env : (string * t) list) = function
  >   | Zero -> true
  >   | Param p -> List.mem_assoc p env
  >   | Succ a -> covers env a
  >   | Max (a, b) | Imax (a, b) -> covers env a && covers env b
  > let rec subst env = function
  >   | Zero -> Zero
  >   | Param p -> List.assoc p env
  >   | Succ a -> Succ (subst env a)
  >   | Max (a,b) -> maximum (subst env a) (subst env b)
  >   | Imax (a,b) -> imax (subst env a) (subst env b)
  > [@@vox.requires covers]
  > let rec values l = function [] -> [] | (n, u) :: rest -> (n, worth l u) :: values l rest
  > let looked_up l (p : string) env = not (List.mem_assoc p env) || value p (values l env) = worth l (List.assoc p env) [@@vox.check]
  > let subst_right l env u = not (covers env u) || worth l (subst env u) = worth (values l env) u [@@vox.check]
  > EOF
  $ vox check subst.ml | grep -v '^Assumes\|^Proof'
  Both AnTT kernels checked 31 claims without axioms.
  subst.ml
       3  positive  safety by Vox
       9  maximum  safety by Vox
      16  imax  safety by Vox
      21  some  safety by Vox
      22  value  safety by Vox
      23  larger  safety by Vox
      24  worth  safety by Vox
      30  same  property by Vox
      31  right  property by Vox
      32  either  property by Vox
      33  above  property by Vox
      34  into_left  property by Vox
      35  into_right  property by Vox
      36  from_left  property by Vox
      37  from_right  property by Vox
      38  maximum_right  property by Vox
      39  imax_right  property by Vox
      40  covers  safety by Vox
      45  subst  contract by Vox
      52  values  safety by Vox
      53  looked_up  property by Vox
      54  subst_right  property by Vox
  subst requires covers

If `imax` always
returned `Max`, the claim would be wrong, because `Imax` is worth nothing if its second level is.

  $ sed 's/else if positive b then maximum a b else Imax (a,b)/else Max (a,b)/' subst.ml > wrong.ml
  $ vox check wrong.ml | head -3
  wrong.ml:39:24: V110 imax_right with l = [("\000", S O)], a = Param "\000", b = Param "" fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose wrong.ml --run
