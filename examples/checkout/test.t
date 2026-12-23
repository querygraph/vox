Follow one price rule through a cart, a checkout and a receipt.

  $ . ../test.sh
  $ check . --expect 'Price.line requires valid ensures fair' --review Price.line
  Target price.ml
  Both AnTT kernels checked 5 claims without axioms.
  price.ml
       1  valid  safety by Vox
       3  limit  contract by Vox
       5  fair  safety by Vox
       8  line  contract by Vox, rule for callers by Vox
  limit requires valid
  line requires valid ensures fair
  Target cart.ml
  Both AnTT kernels checked 4 claims without axioms.
  cart.ml
       1  valid  safety by Vox
       3  fair  safety by Vox
       7  total  contract by Vox, rule for callers by Vox
  Relies on the rules of Price.line. Each library has its own proof.
  total requires valid ensures fair
  Target checkout.ml
  Both AnTT kernels checked 3 claims without axioms.
  checkout.ml
       1  ready  safety by Vox
       3  covered  safety by Vox
       6  pay  contract by Vox
  Relies on the rules of Cart.total. Each library has its own proof.
  pay requires ready ensures covered
  Target receipt.ml
  Both AnTT kernels checked 3 claims without axioms.
  receipt.ml
       1  valid  safety by Vox
       3  nonnegative  safety by Vox
       5  saving  contract by Vox
  Relies on the rules of Cart.total. Each library has its own proof.
  saving requires valid ensures nonnegative
  Confirmed Price.line requires valid ensures fair
  Price.line requires valid ensures fair
    Includes Price.fair, Price.limit, Price.valid
    Callers that rely on it Cart.total
    Callers above those Checkout.pay, Receipt.saving
    To require this contract, add --review Price.line=df302ad2f08f3c924492ccdefff6ecd4acbb93011da921c6accdea2093a94673
  $ run main .
  11310 cents left, 60 saved
  $ cp tests/native.ml native.ml
  $ run native .
  20402 orders checked
  $ edit price.ml '>= 10 then quantity * 45 else quantity * 50' '< 10 then quantity * 50 else quantity * 40'
  $ check . --review Price.line=df302ad2f08f3c924492ccdefff6ecd4acbb93011da921c6accdea2093a94673
  Target price.ml
  Both AnTT kernels checked 5 claims without axioms.
  price.ml
       1  valid  safety by Vox
       3  limit  contract by Vox
       5  fair  safety by Vox
       8  line  contract by Vox, rule for callers by Vox
  limit requires valid
  line requires valid ensures fair
  Target cart.ml
  Both AnTT kernels checked 4 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  cart.ml
       1  valid  safety by Vox
       3  fair  safety by Vox
       7  total  contract by Vox, rule for callers by Vox
  Relies on the rules of Price.line. Each library has its own proof.
  total requires valid ensures fair
  Target checkout.ml
  Both AnTT kernels checked 3 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  checkout.ml
       1  ready  safety by Vox
       3  covered  safety by Vox
       6  pay  contract by Vox
  Relies on the rules of Cart.total. Each library has its own proof.
  pay requires ready ensures covered
  Target receipt.ml
  Both AnTT kernels checked 3 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  receipt.ml
       1  valid  safety by Vox
       3  nonnegative  safety by Vox
       5  saving  contract by Vox
  Relies on the rules of Cart.total. Each library has its own proof.
  saving requires valid ensures nonnegative
  Price.line requires valid ensures fair
    Includes Price.fair, Price.limit, Price.valid
    Callers that rely on it Cart.total
    Callers above those Checkout.pay, Receipt.saving
    Matched --review Price.line=df302ad2f08f3c924492ccdefff6ecd4acbb93011da921c6accdea2093a94673
  $ restore price.ml
  $ edit price.ml '45 else quantity * 50' '55 else quantity * 60'
  $ edit price.ml 'quantity * 50' 'quantity * 60'
  $ check price.ml
  Both AnTT kernels checked 5 claims without axioms.
  price.ml
       1  valid  safety by Vox
       3  limit  contract by Vox
       5  fair  safety by Vox
       8  line  contract by Vox, rule for callers by Vox
  limit requires valid
  line requires valid ensures fair
  $ check cart.ml
  Reused local evidence for 5 claims checked by both AnTT kernels without axioms.
  price.ml
       1  valid  safety by Vox
       3  limit  contract by Vox
       5  fair  safety by Vox
       8  line  contract by Vox, rule for callers by Vox
  limit requires valid
  line requires valid ensures fair
  Both AnTT kernels checked 4 claims without axioms.
  cart.ml
       1  valid  safety by Vox
       3  fair  safety by Vox
       7  total  contract by Vox, rule for callers by Vox
  Relies on the rules of Price.line. Each library has its own proof.
  total requires valid ensures fair
  $ check .
  checkout.ml:6:30: V302 pay needs a proof of postcondition covered. Vox knows only the rule of Cart.total here, not its definition. Use vox model checkout.ml --goal pay for a template.
  The proof is incomplete. A small input may help explain why.
  [1]
  $ vox diagnose checkout.ml --run
  checkout.ml:6:30: V302 pay needs a proof of postcondition covered. Vox knows only the rule of Cart.total here, not its definition. Use vox model checkout.ml --goal pay for a template.
  [1]
  $ check cart.ml --review Price.line=df302ad2f08f3c924492ccdefff6ecd4acbb93011da921c6accdea2093a94673
  price.ml:8:1: V306 changed contract for Price.line. Inspect the predicates with --review Price.line
  [1]
  $ restore price.ml
  $ check . --review Price.line=df302ad2f08f3c924492ccdefff6ecd4acbb93011da921c6accdea2093a94673
  Target price.ml
  Reused local evidence for 5 claims checked by both AnTT kernels without axioms.
  price.ml
       1  valid  safety by Vox
       3  limit  contract by Vox
       5  fair  safety by Vox
       8  line  contract by Vox, rule for callers by Vox
  limit requires valid
  line requires valid ensures fair
  Target cart.ml
  Reused local evidence for 4 claims checked by both AnTT kernels without axioms.
  cart.ml
       1  valid  safety by Vox
       3  fair  safety by Vox
       7  total  contract by Vox, rule for callers by Vox
  Relies on the rules of Price.line. Each library has its own proof.
  total requires valid ensures fair
  Target checkout.ml
  Reused local evidence for 3 claims checked by both AnTT kernels without axioms.
  checkout.ml
       1  ready  safety by Vox
       3  covered  safety by Vox
       6  pay  contract by Vox
  Relies on the rules of Cart.total. Each library has its own proof.
  pay requires ready ensures covered
  Target receipt.ml
  Reused local evidence for 3 claims checked by both AnTT kernels without axioms.
  receipt.ml
       1  valid  safety by Vox
       3  nonnegative  safety by Vox
       5  saving  contract by Vox
  Relies on the rules of Cart.total. Each library has its own proof.
  saving requires valid ensures nonnegative
  Price.line requires valid ensures fair
    Includes Price.fair, Price.limit, Price.valid
    Callers that rely on it Cart.total
    Callers above those Checkout.pay, Receipt.saving
    Matched --review Price.line=df302ad2f08f3c924492ccdefff6ecd4acbb93011da921c6accdea2093a94673
  $ edit vox.project.json ' "price.ml"' ' {"file": "price.ml", "using": ["checkout.ml"]}'
  $ check .
  V301 Vox check failed. cycle in vox.project.json, price.ml uses checkout.ml, checkout.ml uses cart.ml, cart.ml uses price.ml
  [1]
  $ restore vox.project.json
  $ edit vox.project.json 'price.ml", "' ''
  $ check .
  receipt.ml:6:3: V301 receipt.ml calls Price.limit. Add price.ml to the libraries it uses
  [1]
