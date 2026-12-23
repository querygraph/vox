Keep the selected binder, the full address and the first matching alternative.

  $ . ../test.sh
  $ hide parcel.antt
  $ edit parcel.mli 'option [@@vox.law]' 'option'
  $ edit parcel.mli "pick : 'a -> 'a parcel -> 'a [@@vox.law]" "pick : 'a -> 'a parcel -> 'a"
  $ edit parcel.mli ' [@@vox.law]' ''
  $ check parcel.ml --cases 10
  parcel.mli:10:35: V402 sent needs 6 cases with 5 remaining. Raise --cases or write a proof.
  The proof budget ran out. The result is inconclusive.
  [2]
  $ edit parcel.ml '> West (true' '> West (false'
  $ check parcel.ml
  parcel.mli:6:31: V302 AnTT could not prove ready (West false v₀x₁) ≡ true. TypeMismatch: in `check_ready`: expected type `ready (West false v₀x₁) ≡ true`, but this has type `ready (West false v₀x₁) ≡ ready (West false v₀x₁)` Run vox model parcel.ml --goal ready for the full goal.
  parcel.mli:10:35: V302 AnTT could not prove sent ((West false v₀x₀x₁) ∷ v₀x₁) ≡ true. RewriteNoOccurrence: in `check_sent`: `simp` found no instance of an equation of the list in the goal `sent (West false v₀x₀x₁ ∷ v₀x₁) ≡ true`. `simp` looks at what that computes to: a term that the print shows may have computed away Run vox model parcel.ml --goal sent for the full goal.
  The proof is incomplete. A small input may help explain why.
  [1]
  $ vox diagnose parcel.ml --run
  parcel.ml:17:1: V110 Parcel.ready (Parcel.West (false, false)) returned false. The property requires true.
  [1]
  $ restore parcel.antt
  $ restore parcel.ml
  $ restore parcel.mli
  $ edit parcel.ml 'West (true, x)' 'Empty'
  $ check parcel.ml
  parcel.antt:11:34: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_address`: as printed, the two types differ only where one has `West false x` (expected), right after `address d (stamp (West false x)) ≡ address d (`
    and the other has `stamp (West false x)` (found)
    computed as far as they go, the two types are `Path A d x` (expected) and `Path A d d` (found)
    expected type `address d (stamp (West false x)) ≡ address d (West false x)`, but this has type `address d (stamp (West false x)) ≡ address d (stamp (West false x))`
  parcel.antt:19:31: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_pick`: as printed, the two types differ only where one has `address d (West false x)` (expected), right after `pick d (stamp (West false x)) ≡`
    and the other has `pick d (stamp (West false x))` (found)
    computed as far as they go, the two types are `Path A d x` (expected) and `Path A d d` (found)
    expected type `pick d (stamp (West false x)) ≡ address d (West false x)`, but this has type `pick d (stamp (West false x)) ≡ pick d (stamp (West false x))`
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore parcel.ml
  $ edit parcel.ml 'Some x, _ | _, Some x' '_, Some x | Some x, _'
  $ check parcel.ml
  parcel.antt:25:22: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_priority`: as printed, the two types differ only where one has `some x` (expected), right after `priority {A₀ = A} (some x, some y) ≡`
    and the other has `priority {A₀ = A} (some x, some y)` (found)
    computed as far as they go, the two types are `Path (Option A) (some y) (some x)` (expected) and `Path (Option A) (some y) (some y)` (found)
    expected type `priority {A₀ = A} (some x, some y) ≡ some x`, but this has type `priority {A₀ = A} (some x, some y) ≡ priority {A₀ = A} (some x, some y)`
    (to paste this, add: from std.Option use Option)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore parcel.ml
  $ check parcel.ml
  Both AnTT kernels checked 5 claims without axioms.
  parcel.ml
       3  address  author's law law_address in parcel.antt:7
       7  stamp  no direct claim
      13  stamped  no direct claim
      17  ready  property by Vox
      19  pick  author's law law_pick in parcel.antt:15
      26  batch  no direct claim
      30  complete  no direct claim
      34  sent  property by Vox
      36  priority  author's law law_priority in parcel.antt:23
  $ run main parcel.ml
  Ada, Grace, return
  Deliver first to Ada
  $ cp tests/native.ml native.ml
  $ run native parcel.ml
  66430 batches, both defaults and all nine priorities passed
