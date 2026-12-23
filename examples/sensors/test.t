Prove a signed record law and check both native units in an installed client.

  $ . ../test.sh
  $ cat > compare.ml <<'EOF'
  > type point = { x : int; y : int }
  > let order0 p = p.x = p.y
  > let good0 (_ : point) = not (order0 { x = (-5); y = (-2) }) && not (order0 { x = (-2); y = (-5) }) && (order0 { x = (-2); y = (-2) }) && not (order0 { x = (-1); y = (0) }) && not (order0 { x = (0); y = (-1) }) && not (order0 { x = (1); y = (-1) }) && (order0 { x = (0); y = (0) }) && not (order0 { x = (0); y = (3) }) && not (order0 { x = (3); y = (0) }) && not (order0 { x = (2); y = (5) }) && not (order0 { x = (5); y = (2) }) && (order0 { x = (5); y = (5) }) [@@vox.check]
  > let order1 p = p.x <> p.y
  > let good1 (_ : point) = (order1 { x = (-5); y = (-2) }) && (order1 { x = (-2); y = (-5) }) && not (order1 { x = (-2); y = (-2) }) && (order1 { x = (-1); y = (0) }) && (order1 { x = (0); y = (-1) }) && (order1 { x = (1); y = (-1) }) && not (order1 { x = (0); y = (0) }) && (order1 { x = (0); y = (3) }) && (order1 { x = (3); y = (0) }) && (order1 { x = (2); y = (5) }) && (order1 { x = (5); y = (2) }) && not (order1 { x = (5); y = (5) }) [@@vox.check]
  > let order2 p = p.x < p.y
  > let good2 (_ : point) = (order2 { x = (-5); y = (-2) }) && not (order2 { x = (-2); y = (-5) }) && not (order2 { x = (-2); y = (-2) }) && (order2 { x = (-1); y = (0) }) && not (order2 { x = (0); y = (-1) }) && not (order2 { x = (1); y = (-1) }) && not (order2 { x = (0); y = (0) }) && (order2 { x = (0); y = (3) }) && not (order2 { x = (3); y = (0) }) && (order2 { x = (2); y = (5) }) && not (order2 { x = (5); y = (2) }) && not (order2 { x = (5); y = (5) }) [@@vox.check]
  > let order3 p = p.x > p.y
  > let good3 (_ : point) = not (order3 { x = (-5); y = (-2) }) && (order3 { x = (-2); y = (-5) }) && not (order3 { x = (-2); y = (-2) }) && not (order3 { x = (-1); y = (0) }) && (order3 { x = (0); y = (-1) }) && (order3 { x = (1); y = (-1) }) && not (order3 { x = (0); y = (0) }) && not (order3 { x = (0); y = (3) }) && (order3 { x = (3); y = (0) }) && not (order3 { x = (2); y = (5) }) && (order3 { x = (5); y = (2) }) && not (order3 { x = (5); y = (5) }) [@@vox.check]
  > let order4 p = p.x <= p.y
  > let good4 (_ : point) = (order4 { x = (-5); y = (-2) }) && not (order4 { x = (-2); y = (-5) }) && (order4 { x = (-2); y = (-2) }) && (order4 { x = (-1); y = (0) }) && not (order4 { x = (0); y = (-1) }) && not (order4 { x = (1); y = (-1) }) && (order4 { x = (0); y = (0) }) && (order4 { x = (0); y = (3) }) && not (order4 { x = (3); y = (0) }) && (order4 { x = (2); y = (5) }) && not (order4 { x = (5); y = (2) }) && (order4 { x = (5); y = (5) }) [@@vox.check]
  > let order5 p = p.x >= p.y
  > let good5 (_ : point) = not (order5 { x = (-5); y = (-2) }) && (order5 { x = (-2); y = (-5) }) && (order5 { x = (-2); y = (-2) }) && not (order5 { x = (-1); y = (0) }) && (order5 { x = (0); y = (-1) }) && (order5 { x = (1); y = (-1) }) && (order5 { x = (0); y = (0) }) && not (order5 { x = (0); y = (3) }) && (order5 { x = (3); y = (0) }) && not (order5 { x = (2); y = (5) }) && (order5 { x = (5); y = (2) }) && (order5 { x = (5); y = (5) }) [@@vox.check]
  > EOF
  $ check compare.ml
  Both AnTT kernels checked 6 claims without axioms.
  compare.ml
       2  order0  no direct claim
       3  good0  property by Vox
       4  order1  no direct claim
       5  good1  property by Vox
       6  order2  no direct claim
       7  good2  property by Vox
       8  order3  no direct claim
       9  good3  property by Vox
      10  order4  no direct claim
      11  good4  property by Vox
      12  order5  no direct claim
      13  good5  property by Vox
  $ vox diagnose gauge.ml --stdin --run
  gauge.ml:1:1: V202 Cannot check this file while gauge.mli fails. gauge.mli:1:1: V202 Error: The implementation gauge.ml does not match the interface gauge.cmi: 
         The type reading is required but not provided
         File "gauge.mli", line 1, characters 0-45: Expected declaration
         The value clamp is required but not provided
         File "gauge.mli", line 2, characters 0-42: Expected declaration
         The value clean is required but not provided
         File "gauge.mli", line 3, characters 0-41: Expected declaration
  [1]
  $ check gauge.ml --cases 8
  gauge.mli:3:29: V402 clean needs 9 cases with 8 remaining. Raise --cases or write a proof.
  The proof budget ran out. The result is inconclusive.
  [2]
  $ edit gauge.ml 'clamp x = ' 'clamp x = let _ = x.level + 1 in '
  $ vox diagnose gauge.ml --run
  gauge.ml:2:23: V110 clamp with x = { station = 0; level = max_int } fails because max_int + 1 wraps to min_int. Native call produced { station = 0; level = 4611686018427387903 }.
  [1]
  $ restore gauge.ml
  $ edit gauge.ml '0 } else x' '0 } else { station = 0; level = 0 }'
  $ check gauge.ml
  gauge.antt:13:26: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_clamp`: computed as far as they go, the two types differ only where one has `s` (expected) and the other has `(pos 0)` (found)
    as printed, the two types differ only where one has `Make_reading s (floorLevel (pos 0))` (expected), right after `clamp (Make_reading s (pos 0)) ≡`
    and the other has `clamp (Make_reading s (pos 0))` (found)
    expected type `clamp (Make_reading s (pos 0)) ≡ Make_reading s (floorLevel (pos 0))`, but this has type `clamp (Make_reading s (pos 0)) ≡ clamp (Make_reading s (pos 0))`
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore gauge.ml
  $ edit gauge.ml '0 } else x' '0 } else { x with level = 0 }'
  $ check gauge.ml
  gauge.antt:14:29: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_clamp`: computed as far as they go, the two types differ only where one has `(suc n)` (expected) and the other has `0` (found)
    as printed, the two types differ only where one has `Make_reading s (floorLevel (pos (suc n)))` (expected), right after `clamp (Make_reading s (pos (suc n))) ≡`
    and the other has `clamp (Make_reading s (pos (suc n)))` (found)
    expected type `clamp (Make_reading s (pos (suc n))) ≡ Make_reading s (floorLevel (pos (suc n)))`, but this has type `clamp (Make_reading s (pos (suc n))) ≡ clamp (Make_reading s (pos (suc n)))`
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore gauge.ml
  $ check gauge.ml
  Both AnTT kernels checked 2 claims without axioms.
  gauge.ml
       2  clamp  author's law law_clamp in gauge.antt:10
       3  clean  property by Vox
  $ check survey.ml --using gauge.ml
  Both AnTT kernels checked 4 claims and 24 scheduler claims without axioms.
  gauge.ml
       2  clamp  author's law law_clamp in gauge.antt:10
       3  clean  property by Vox
  survey.ml
       1  batch  safety by Vox
       4  audit  property by Vox
  batch checks ~jobs then ~grain and rejects nonpositive values.
  batch requires pool on its owning coordinator inside with_pool with no other active batch.
  audit checks ~jobs then ~grain and rejects nonpositive values.
  audit requires pool on its owning coordinator inside with_pool with no other active batch.
  $ run main 'survey.ml --using gauge.ml'
  9 0
  7 25
  $ cp tests/native.ml native.ml
  $ run native 'survey.ml --using gauge.ml'
  108525 readings passed
