Keep a public shipping rule across builds and across a module boundary.

  $ . ../test.sh
  $ check . --expect 'Rate.quote requires valid ensures standard' --expect 'Cart.handles check'
  Target rate.ml
  Both AnTT kernels checked 4 claims without axioms.
  rate.ml
       1  valid  safety by Vox
       3  standard  safety by Vox
       6  quote  contract by Vox, rule for callers by Vox
  quote requires valid ensures standard
  Target cart.ml
  Both AnTT kernels checked 2 claims without axioms.
  cart.ml
       1  postage  safety by Vox
       4  handles  property by Vox
  Relies on the rules of Rate.quote. Each library has its own proof.
  Confirmed Rate.quote requires valid ensures standard
  Confirmed Cart.handles check
  $ check . --expect 'Rate.quote requires valid ensures standard' --expect 'Cart.handles check' --summary
  Target functions with a direct claim
      3 / 3    rate.ml (reused)
      2 / 2    cart.ml using rate.ml (reused)
  5 of 5 target functions have a direct claim.
  Generated claims 6, hand proofs 0, author's laws 0.
  Counts exclude scheduler claims and provider copies.
  Omit --summary for the claims, assumptions and proof locations.
  Confirmed Rate.quote requires valid ensures standard
  Confirmed Cart.handles check
  $ check rate.ml --expect 'Rate.quote requires valid ensures standard'
  Reused local evidence for 4 claims checked by both AnTT kernels without axioms.
  rate.ml
       1  valid  safety by Vox
       3  standard  safety by Vox
       6  quote  contract by Vox, rule for callers by Vox
  quote requires valid ensures standard
  Confirmed Rate.quote requires valid ensures standard
  $ check cart.ml --using rate.ml --expect 'Rate.quote requires valid ensures standard' --expect 'Cart.handles check'
  Reused local evidence for 4 claims checked by both AnTT kernels without axioms.
  rate.ml
       1  valid  safety by Vox
       3  standard  safety by Vox
       6  quote  contract by Vox, rule for callers by Vox
  quote requires valid ensures standard
  Reused local evidence for 2 claims checked by both AnTT kernels without axioms.
  cart.ml
       1  postage  safety by Vox
       4  handles  property by Vox
  Relies on the rules of Rate.quote. Each library has its own proof.
  Confirmed Rate.quote requires valid ensures standard
  Confirmed Cart.handles check
  $ check . --expect 'Rate.quote ensures standard'
  rate.ml:6:1: V305 expected Rate.quote ensures standard, found requires valid ensures standard
  [1]
  $ check . --summary --expect 'Rate.quote requires positive ensures standard'
  rate.ml:6:1: V305 expected Rate.quote requires positive ensures standard, found requires valid ensures standard
  [1]
  $ check rate.ml --expect 'Cart.handles check'
  rate.ml:1:1: V305 expected Cart.handles check, unit was not checked
  [1]
  $ check . --expect 'Cart.postage check'
  cart.ml:1:1: V305 expected Cart.postage check, found no direct result proof
  [1]
  $ run main .
  invalid subtotal
  499 cents
  0 cents
  0 cents
  $ cp tests/native.ml native.ml
  $ run native .
  18434 postage checks passed
  $ edit rate.ml 'subtotal <' 'subtotal <='
  $ edit rate.mli '  [@@vox.ensures standard]
  > ' ''
  $ check . --expect 'Rate.quote requires valid ensures standard'
  rate.ml:6:1: V305 expected Rate.quote requires valid ensures standard, found no public result rule
  [1]
  $ check . --summary
  Target functions with a direct claim
      3 / 3    rate.ml (reused)
      2 / 2    cart.ml using rate.ml (reused)
  5 of 5 target functions have a direct claim.
  Generated claims 5, hand proofs 0, author's laws 0.
  Counts exclude scheduler claims and provider copies.
  Omit --summary for the claims, assumptions and proof locations.
  $ check cart.ml --using rate.ml --expect 'Rate.quote requires valid ensures standard'
  rate.ml:6:1: V305 expected Rate.quote requires valid ensures standard, found no public result rule
  [1]
  $ restore rate.mli
  $ check rate.ml --expect 'Rate.quote requires valid ensures standard'
  rate.ml:7:3: V110 quote with subtotal = 5000 fails because the result violates standard(5000, 499).
  The model found a counterexample. To test trusted code locally, run
    vox diagnose rate.ml --run
  [1]
  $ restore rate.ml
  $ edit rate.ml '< 5000 then 499 else 0' '>= 5000 then 0 else 499'
  $ check . --summary --expect 'Rate.quote requires valid ensures standard' --expect 'Cart.handles check'
  Target functions with a direct claim
      3 / 3    rate.ml (built)
      2 / 2    cart.ml using rate.ml (recompiled, same proof)
  5 of 5 target functions have a direct claim.
  Generated claims 6, hand proofs 0, author's laws 0.
  Counts exclude scheduler claims and provider copies.
  Omit --summary for the claims, assumptions and proof locations.
  Confirmed Rate.quote requires valid ensures standard
  Confirmed Cart.handles check
