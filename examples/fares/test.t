Insist on the reviewed price when both the rule and implementation can change.

  $ . ../test.sh
  $ check . --expect 'Fare.ticket requires valid ensures correct' --review Fare.ticket --review Gate.allowed
  Target fare.ml
  Both AnTT kernels checked 6 claims without axioms.
  fare.ml
       1  valid  safety by Vox
       3  standard (private)  safety by Vox
       5  adult (private)  safety by Vox
       8  correct  safety by Vox
      11  ticket  contract by Vox, rule for callers by Vox
  ticket requires valid ensures correct
  Target gate.ml
  Both AnTT kernels checked 2 claims without axioms.
  gate.ml
       1  buy  safety by Vox
       4  allowed  property by Vox
  Relies on the rules of Fare.ticket. Each library has its own proof.
  Confirmed Fare.ticket requires valid ensures correct
  Fare.ticket requires valid ensures correct
    Includes Fare.adult, Fare.correct, Fare.standard, Fare.valid
    Callers that rely on it Gate.allowed, Gate.buy
    To require this contract, add --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  Gate.allowed check
    Includes Fare.ticket, Fare.valid, Gate.allowed, Gate.buy
    To require this contract, add --review Gate.allowed=7b06d748d767fdd7aa84c4d50683f311b0fb2e42c29ad425df52f9a185bb5fe1
  $ run main .
  invalid age
  0 cents
  250 cents
  100 cents
  $ cp tests/native.ml native.ml
  $ run native .
  11003 fares checked
  $ check . --summary --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  Target functions with a direct claim
      5 / 5    fare.ml (reused)
      2 / 2    gate.ml using fare.ml (reused)
  7 of 7 target functions have a direct claim.
  Generated claims 8, hand proofs 0, author's laws 0.
  Counts exclude scheduler claims and provider copies.
  Omit --summary for the claims, assumptions and proof locations.
  Fare.ticket requires valid ensures correct
    Includes Fare.adult, Fare.correct, Fare.standard, Fare.valid
    Callers that rely on it Gate.allowed, Gate.buy
    Matched --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  $ check fare.ml --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  Reused local evidence for 6 claims checked by both AnTT kernels without axioms.
  fare.ml
       1  valid  safety by Vox
       3  standard (private)  safety by Vox
       5  adult (private)  safety by Vox
       8  correct  safety by Vox
      11  ticket  contract by Vox, rule for callers by Vox
  ticket requires valid ensures correct
  Fare.ticket requires valid ensures correct
    Includes Fare.adult, Fare.correct, Fare.standard, Fare.valid
    Matched --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  $ check fare.ml --only ticket --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  Both AnTT kernels checked 6 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  fare.ml
       1  valid  safety by Vox
       3  standard (private)  safety by Vox
       5  adult (private)  safety by Vox
       8  correct  safety by Vox
      11  ticket  contract by Vox, rule for callers by Vox
  Fare selects ticket. Checked source includes valid, standard, adult, correct, ticket.
    Export valid at interface line 1 is included.
    Export correct at interface line 2 is included.
    Export ticket at interface line 3 is included.
  ticket requires valid ensures correct
  Fare.ticket requires valid ensures correct
    Includes Fare.adult, Fare.correct, Fare.standard, Fare.valid
    Matched --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  $ check gate.ml --using fare.ml --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  Reused local evidence for 6 claims checked by both AnTT kernels without axioms.
  fare.ml
       1  valid  safety by Vox
       3  standard (private)  safety by Vox
       5  adult (private)  safety by Vox
       8  correct  safety by Vox
      11  ticket  contract by Vox, rule for callers by Vox
  ticket requires valid ensures correct
  Reused local evidence for 2 claims checked by both AnTT kernels without axioms.
  gate.ml
       1  buy  safety by Vox
       4  allowed  property by Vox
  Relies on the rules of Fare.ticket. Each library has its own proof.
  Fare.ticket requires valid ensures correct
    Includes Fare.adult, Fare.correct, Fare.standard, Fare.valid
    Callers that rely on it Gate.allowed, Gate.buy
    Matched --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  $ edit fare.ml 'let valid ' '(* The thresholds stay in the contract. *)
  > let other n = n
  > 
  > let valid '
  $ check fare.ml --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  Both AnTT kernels checked 7 claims without axioms.
  fare.ml
       2  other (private)  safety by Vox
       4  valid  safety by Vox
       6  standard (private)  safety by Vox
       8  adult (private)  safety by Vox
      11  correct  safety by Vox
      14  ticket  contract by Vox, rule for callers by Vox
  ticket requires valid ensures correct
  Fare.ticket requires valid ensures correct
    Includes Fare.adult, Fare.correct, Fare.standard, Fare.valid
    Matched --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  $ restore fare.ml
  $ edit fare.ml '< 12 then 0 else if age < 65 then 250 else 100' '>= 65 then 100 else if age < 12 then 0 else 250'
  $ check fare.ml --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  Both AnTT kernels checked 6 claims without axioms.
  fare.ml
       1  valid  safety by Vox
       3  standard (private)  safety by Vox
       5  adult (private)  safety by Vox
       8  correct  safety by Vox
      11  ticket  contract by Vox, rule for callers by Vox
  ticket requires valid ensures correct
  Fare.ticket requires valid ensures correct
    Includes Fare.adult, Fare.correct, Fare.standard, Fare.valid
    Matched --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  $ restore fare.ml
  $ edit fare.ml '65 then 250' '65 then 0'
  $ edit fare.ml ' = amount ' ' = amount <'
  $ check fare.ml --summary --expect 'Fare.ticket requires valid ensures correct' --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  fare.ml:11:1: V306 changed contract for Fare.ticket. Inspect the predicates with --review Fare.ticket
  [1]
  $ check fare.ml --expect 'Fare.ticket requires valid ensures correct' --review Fare.ticket
  Reused local evidence for 6 claims checked by both AnTT kernels without axioms.
  fare.ml
       1  valid  safety by Vox
       3  standard (private)  safety by Vox
       5  adult (private)  safety by Vox
       8  correct  safety by Vox
      11  ticket  contract by Vox, rule for callers by Vox
  ticket requires valid ensures correct
  Confirmed Fare.ticket requires valid ensures correct
  Fare.ticket requires valid ensures correct
    Includes Fare.adult, Fare.correct, Fare.standard, Fare.valid
    To require this contract, add --review Fare.ticket=e5ab1bcfecf58bcb499f90fb6e95410c7d3ec30e631fc29bf7948dccd7c9080c
  $ restore fare.ml
  $ edit fare.ml 'age price =
  >   if age < 12 then price = 0 else adult age price' '(_ : int) (_ : int) = true'
  $ check fare.ml --summary --expect 'Fare.ticket requires valid ensures correct' --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  fare.ml:10:1: V306 changed contract for Fare.ticket. Inspect the predicates with --review Fare.ticket
  [1]
  $ check fare.ml --expect 'Fare.ticket requires valid ensures correct' --review Fare.ticket
  Reused local evidence for 6 claims checked by both AnTT kernels without axioms.
  fare.ml
       1  valid  safety by Vox
       3  standard (private)  safety by Vox
       5  adult (private)  safety by Vox
       8  correct  safety by Vox
      10  ticket  contract by Vox, rule for callers by Vox
  ticket requires valid ensures correct
  Confirmed Fare.ticket requires valid ensures correct
  Fare.ticket requires valid ensures correct
    Includes Fare.correct, Fare.valid
    To require this contract, add --review Fare.ticket=59a8810245d39b26498b579cc750b069ff58f4be11496c5c3098ba7095e55793
  $ restore fare.ml
  $ edit fare.ml 'age = 0 <=' 'age = 0 <'
  $ check fare.ml --summary --expect 'Fare.ticket requires valid ensures correct' --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  fare.ml:11:1: V306 changed contract for Fare.ticket. Inspect the predicates with --review Fare.ticket
  [1]
  $ check fare.ml --expect 'Fare.ticket requires valid ensures correct' --review Fare.ticket
  Reused local evidence for 6 claims checked by both AnTT kernels without axioms.
  fare.ml
       1  valid  safety by Vox
       3  standard (private)  safety by Vox
       5  adult (private)  safety by Vox
       8  correct  safety by Vox
      11  ticket  contract by Vox, rule for callers by Vox
  ticket requires valid ensures correct
  Confirmed Fare.ticket requires valid ensures correct
  Fare.ticket requires valid ensures correct
    Includes Fare.adult, Fare.correct, Fare.standard, Fare.valid
    To require this contract, add --review Fare.ticket=732b5207b3cfd0bc38ffc1db29ca41bd3c9c3614c922a7b718f270490dc48525
  $ restore fare.ml
  $ edit fare.ml '65 then 250' '65 then 0'
  $ check fare.ml --review Fare.ticket=080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58
  fare.ml:12:3: V110 ticket with age = 12 fails because the result violates correct(12, 0).
  The model found a counterexample. To test trusted code locally, run
    vox diagnose fare.ml --run
  [1]
  $ restore fare.ml

A file of approved rules holds the project to both rules. With --strict, the project is also held to the file.

  $ approve() { echo "{\"format\":\"approved-rules-1\",\"tool\":\"vox\",\"rules\":[$1]}" > vox-approvals.json; }
  $ ticket='{"file":"fare.ml","function":"ticket","digest":"080186631e88d451fb884c36a5014d08331a9caff9d1fea8bae23082c6440b58"}'
  $ allowed='{"file":"gate.ml","function":"allowed","digest":"7b06d748d767fdd7aa84c4d50683f311b0fb2e42c29ad425df52f9a185bb5fe1"}'
  $ approve "$ticket,$allowed"
  $ check . --summary --approved vox-approvals.json --strict | tail -n 2
  Approved rules that still hold 2
  This check has no rule without an approval.

Only the price was approved. The wrong price goes into a new file, with the loose rule that lets it pass,
and the project checks that file in place of the old one. The check passes, and names what it didn't
compare. With --strict it stops: the project has to check the file of each approved rule.

  $ approve "$ticket"
  $ sed -e 's/amount = 250/amount <= 250/' -e 's/then 250 else 100/then 0 else 100/' fare.ml > cheap.ml; cp fare.mli cheap.mli
  $ edit gate.ml 'Fare.valid' 'Cheap.valid'; edit gate.ml 'Fare.ticket' 'Cheap.ticket'
  $ edit vox.project.json '"fare.ml",' '"cheap.ml",'; edit vox.project.json '"using": "fare.ml"' '"using": "cheap.ml"'
  $ check . --summary --approved vox-approvals.json | tail -n 5
  Approved rules of files outside this check 1
    ticket in fare.ml
  Rules that vox-approvals.json doesn't have 2
    ticket in cheap.ml
    allowed in gate.ml
  $ check . --summary --approved vox-approvals.json --strict
  vox-approvals.json:1:1: V306 ticket in fare.ml is approved here, but the project doesn't check fare.ml. Add the file to the project, or take the rule out
  [1]

Taking the old rule out of the file doesn't help. Each new rule needs a line there, which a person adds.

  $ approve ""
  $ check . --summary --approved vox-approvals.json --strict
  cheap.ml:11:1: V306 ticket has a rule that vox-approvals.json doesn't have. Read it with --review Cheap.ticket, and if it is the rule that you want, add {"file":"cheap.ml","function":"ticket","digest":"6585749e0c9c32a301c158829ca1ee0b4c840641be76a36519f3e0fb0af83263"} there. Also look at allowed in gate.ml
  [1]
  $ restore gate.ml; restore vox.project.json; rm cheap.ml cheap.mli vox-approvals.json
