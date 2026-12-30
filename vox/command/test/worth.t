`subst` of LeanOx's lib/level.ml puts levels in place of the parameters of a level. The result is worth what the
level is worth if each parameter has the worth of its level. `subst`, `positive` and `imax` are copied
without a change, and `maximum` without some of its shortcuts. `step` says what `imax` does with parts that
keep their worth. The other properties are about `larger` and the two functions that simplify.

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
  >   if a = Zero || a = b then b else if b = Zero then a else Max (a,b)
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
  > let maximum_right l a b = worth l (maximum a b) = larger (worth l a) (worth l b) [@@vox.check]
  > let imax_right l a b = worth l (imax a b) = (match worth l b with O -> O | S _ as n -> larger (worth l a) n) [@@vox.check]
  > let step l vals x y a b = not (worth l x = worth vals a && worth l y = worth vals b) || worth l (imax x y) = worth vals (Imax (a, b)) [@@vox.check]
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
  Both AnTT kernels checked 28 claims without axioms.
  subst.ml
       3  positive  safety by Vox
       9  maximum  safety by Vox
      12  imax  safety by Vox
      17  some  safety by Vox
      18  value  safety by Vox
      19  larger  safety by Vox
      20  worth  safety by Vox
      26  same  property by Vox
      27  right  property by Vox
      28  either  property by Vox
      29  above  property by Vox
      30  maximum_right  property by Vox
      31  imax_right  property by Vox
      32  step  property by Vox
      33  covers  safety by Vox
      38  subst  contract by Vox
      45  values  safety by Vox
      46  looked_up  property by Vox
      47  subst_right  property by Vox
  subst requires covers

If `imax` always
returned `Max`, the claim would be wrong, because `Imax` is worth nothing if its second level is.

  $ sed 's/else if positive b then maximum a b else Imax (a,b)/else Max (a,b)/' subst.ml > wrong.ml
  $ vox check wrong.ml | head -3
  wrong.ml:31:24: V110 imax_right with l = [("\000", S O)], a = Param "\000", b = Param "" fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose wrong.ml --run
