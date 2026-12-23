Named constants, labels, and what is left after a division.

  $ . ../test.sh
  $ check clock.ml
  Both AnTT kernels checked 10 claims without axioms.
  clock.ml
       8  on_clock  safety by Vox
      10  valid  safety by Vox
      16  since_midnight  contract by Vox
      20  time_of  contract by Vox
      25  shows_valid  property by Vox
      28  same_seconds  property by Vox
      32  same_time  property by Vox
      37  later_requires  safety by Vox
      38  later_ensures  safety by Vox
      39  later  contract by Vox
  since_midnight requires valid
  time_of requires on_clock
  later requires later_requires ensures later_ensures [int, int]
  $ run main clock.ml
  00:00:00
  12:34:56
  00:34:56
  $ cp tests/native.ml native.ml
  $ run native clock.ml
  86400 seconds agree

Each of these mistakes has a small example

  $ edit clock.ml 'rest / minute' 's / minute'
  $ vox diagnose clock.ml --run
  clock.ml:25:21: V110 shows_valid with s = 3600 fails because the checked property returns false. Native call produced false.
  [1]
  $ restore clock.ml
  $ edit clock.ml 's < day' 's <= day'
  $ vox diagnose clock.ml --run
  clock.ml:25:21: V110 shows_valid with s = 86400 fails because the checked property returns false. Native call produced false.
  [1]
  $ restore clock.ml
  $ edit clock.ml 'by <= max_int - day' 'by <= max_int'
  $ vox diagnose clock.ml --run
  clock.ml:39:21: V110 later with by = 4611686018427301505, now = 86399 fails because 86399 + 4611686018427301505 wraps to min_int. Native call produced -27904.
  [1]
  $ restore clock.ml
  $ edit clock.ml '0 <= by && by' 'by'
  $ vox diagnose clock.ml --run
  clock.ml:39:21: V110 later with by = -1, now = 0 fails because the result violates later_ensures(-1, 0, -1). Native test later_ensures returned false. Native call produced -1.
  [1]
  $ restore clock.ml

Division rounds towards zero, and so a remainder can be negative

  $ cat > rounding.ml <<'EOF'
  > let whole n = n / 7 * 7 + n mod 7 = n [@@vox.check]
  > let small n = let r = n mod 7 in -7 < r && r < 7 [@@vox.check]
  > let sign n = if n >= 0 then n mod 7 >= 0 else n mod 7 <= 0 [@@vox.check]
  > let even n = n mod 2 = 0
  > let leap y = (y mod 4 = 0 && y mod 100 <> 0) || y mod 400 = 0
  > let slot_requires ~size key = size > 0 && key >= 0
  > let slot_ensures ~size _ r = 0 <= r && r < size
  > let slot ~size key = key mod size [@@vox.requires slot_requires] [@@vox.ensures slot_ensures]
  > let up n = if n >= max_int - 9 then n else (n + 9) / 10 * 10
  > let round_up n = up n >= n [@@vox.check]
  > EOF
  $ check rounding.ml
  Both AnTT kernels checked 10 claims without axioms.
  rounding.ml
       1  whole  property by Vox
       2  small  property by Vox
       3  sign  property by Vox
       4  even  safety by Vox
       5  leap  safety by Vox
       6  slot_requires  safety by Vox
       7  slot_ensures  safety by Vox
       8  slot  contract by Vox
       9  up  safety by Vox
      10  round_up  property by Vox
  slot requires slot_requires ensures slot_ensures [int]
  $ edit rounding.ml '(n + 9)' '(n + 8)'
  $ vox diagnose rounding.ml --run
  rounding.ml:10:18: V110 round_up with n = 1 fails because the checked property returns false. Native call produced false.
  [1]
  $ restore rounding.ml
  $ edit rounding.ml '-7 < r' '0 <= r'
  $ vox diagnose rounding.ml --run
  rounding.ml:2:15: V110 small with n = -1 fails because the checked property returns false. Native call produced false.
  [1]
  $ restore rounding.ml

Constants and other names for types can come from a library, and types can use each other's names

  $ cat > prices.ml <<'EOF'
  > type cents = int
  > let limit = 100
  > type basket = { total : cents; code : code option } and code = Half | Off of cents
  > EOF
  $ sed 's/^let limit = 100/val limit : int/' prices.ml > prices.mli
  $ cat > shop.ml <<'EOF'
  > open Prices
  > let small (total : cents) = 0 <= total && total <= limit
  > let paid { total; code } = match code with
  >   | Some Half -> total - total / 2
  >   | Some (Off n) when n >= 0 && n <= total -> total - n
  >   | Some (Off _) | None -> total
  > let sane b = small b.total
  > let fine (_ : basket) result = small result
  > let paid' b = paid b [@@vox.requires sane] [@@vox.ensures fine]
  > EOF
  $ check shop.ml --using prices.ml
  Both AnTT kernels checked 5 claims without axioms.
  shop.ml
       2  small  safety by Vox
       3  paid  safety by Vox
       7  sane  safety by Vox
       8  fine  safety by Vox
       9  paid'  contract by Vox
  paid' requires sane ensures fine
  $ edit shop.ml 'n >= 0 && ' ''
  $ vox diagnose shop.ml --using prices.ml --run
  shop.ml:5:37: V110 paid with arg = { total = 0; code = Some (Prices.Off min_int) } fails because 0 - min_int wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ restore shop.ml
