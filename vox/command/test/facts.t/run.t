AnTT gets the same results as the compiled programs, and doesn't accept another one.

  $ vox check facts.ml | head -1
  Both AnTT kernels checked 56 claims without axioms.
  $ sed '/^let fact0_1/s/ -> true | _ -> false/ -> false | _ -> true/' facts.ml > wrong.ml
  $ vox check wrong.ml | head -1 | cut -c1-40
  wrong.ml:6:25: V110 fact0_1 with n = 1 fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose wrong.ml --run
