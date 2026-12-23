Check eligibility, the duty to test presence and the first result.

  $ . ../test.sh
  $ cat > service.ml <<'EOF'
  > let primary = function
  >   | Some b, _ | _, Some b when b -> true
  >   | _ -> false
  > let both x y = primary (Some x, Some y) = x [@@vox.check]
  > let backup b = primary (None, Some b) = b [@@vox.check]
  > EOF
  $ check service.ml
  Both AnTT kernels checked 2 claims without axioms.
  service.ml
       1  primary  no direct claim
       4  both  property by Vox
       5  backup  property by Vox
  $ cat > overlap.ml <<'EOF'
  > let () =
  >   List.iter (fun a ->
  >     assert (Service.backup a);
  >     List.iter (fun b -> assert (Service.both a b)) [false; true]) [false; true]
  > EOF
  $ run overlap service.ml
  $ edit service.ml 'Some b, _ | _, Some b' '_, Some b | Some b, _'
  $ check service.ml
  service.ml:4:45: V302 AnTT could not prove both false true ≡ true. TypeMismatch: in `check_both`: expected type `both false true ≡ true`, but this has type `both false true ≡ both false true` Run vox model service.ml --goal both for the full goal.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose service.ml --run
  [1]
  $ hide shift.antt
  $ edit shift.mli "list -> 'a option [@@vox.law]" "list -> 'a option"
  $ edit shift.mli ' [@@vox.law]' ''
  $ check shift.ml --cases 9
  shift.mli:8:31: V402 eligible needs 5 cases with 4 remaining. Raise --cases or write a proof.
  The proof budget ran out. The result is inconclusive.
  [2]
  $ edit shift.ml ' | Vacant -> None
  >  ' ''
  $ check shift.ml
  shift.ml:17:14: V302 AnTT could not prove admit₀select Vacant ≡ true. TypeMismatch: in `calls_select`: computed as far as they go, the two types are `Path Bool false true` (expected) and `Path Bool false false` (found) Check calls where released requires present. Run vox model shift.ml --goal select for the full goal.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose shift.ml --run
  [1]
  $ restore shift.ml
  $ edit shift.ml ', _) when ' ', _) when not '
  $ check shift.ml
  shift.mli:8:31: V302 AnTT could not prove eligible (Desk v₀x₀ false) ≡ true. TypeMismatch: in `check_eligible`: expected type `eligible (Desk v₀x₀ false) ≡ true`, but this has type `eligible (Desk v₀x₀ false) ≡ eligible (Desk v₀x₀ false)` Run vox model shift.ml --goal eligible for the full goal.
  The proof is incomplete. A small input may help explain why.
  [1]
  $ vox diagnose shift.ml --run
  shift.ml:25:1: V110 Shift.eligible (Shift.Desk (false, false)) returned false. The property requires true.
  [1]
  $ restore shift.antt
  $ restore shift.ml
  $ restore shift.mli
  $ edit shift.ml 'found -> found' 'found -> (match scan rest with None -> found | Some _ as later -> later)'
  $ check shift.ml
  shift.antt:27:39: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_scan`: computed as far as they go, the two types differ only where one has `some x` (expected) and the other has `scan (Desk x true ∷ rest)` (found)
    expected type `scan (Desk x true ∷ rest) ≡ all (Desk x true ∷ rest)`, but this has type `scan (Desk x true ∷ rest) ≡ scan (Desk x true ∷ rest)`
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore shift.ml
  $ check shift.ml
  Both AnTT kernels checked 4 claims without axioms.
  shift.ml
       3  present  no direct claim
       7  released  no direct claim
      12  ticket  no direct claim
      16  select  call conditions by Vox, author's law law_select in shift.antt:15
      21  should_run  no direct claim
      25  eligible  property by Vox
      31  scan  author's law law_scan in shift.antt:22
      38  collect  no direct claim
      45  first  no direct claim
      49  all  no direct claim
  select calls released at 18:14 under present.
  released requires present
  $ run main shift.ml
  Next up is Ari
  $ cp tests/native.ml native.ml
  $ run native shift.ml
  66430 short queues and two long waits passed
