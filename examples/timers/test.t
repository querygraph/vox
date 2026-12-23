One installed command for a data proof and a parallel machine proof.

  $ . ../test.sh
  $ edit timers.ml 'if running n then tick n else' 'let _ = tick n in'
  $ vox diagnose timers.ml --run
  timers.ml:12:22: V110 left with n = 0 fails because the call to tick requires running(0). Native test running returned false. Native call produced 0.
  [1]
  $ restore timers.ml
  $ edit timers.ml 'Finished = Finished' 'Finished = Waiting'
  $ check timers.ml
  timers.mli:7:29: V302 AnTT could not prove terminal false ≡ true. TypeMismatch: in `check_terminal`: expected type `terminal false ≡ true`, but this has type `terminal false ≡ terminal false` Run vox model timers.ml --goal terminal for the full goal.
  The proof is incomplete. A small input may help explain why.
  [1]
  $ vox diagnose timers.ml --run
  timers.ml:17:1: V110 Timers.terminal false returned false. The property requires true.
  [1]
  $ restore timers.ml
  $ edit timers.ml 'else t = 0)
  > ' 'else t = 0)
  > 
  > let bad state n = update (tick n = 0) state
  > '
  $ check timers.ml
  timers.ml:41:27: V110 bad with state = Waiting, n = 0 fails because the call to tick requires running(0).
  The model found a counterexample. To test trusted code locally, run
    vox diagnose timers.ml --run
  [1]
  $ restore timers.ml
  $ edit timers.antt ') ≡ close ' ') ≡ '
  $ check timers.ml
  timers.antt:7:24: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_close`: computed as far as they go, the two types differ only where one has `x` (expected) and the other has `Finished` (found)
    expected type `close (close (x ∷ xs)) ≡ x ∷ xs`, but this has type `Finished ∷ close (close xs) ≡ Finished ∷ xs`
    `close xs` computes no further: `close` matches on `xs`
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore timers.antt
  $ vox model timers.ml --goal tick --cases 0
  -- abbrev pub Goal_tick : Type 0
  -- Goal_tick =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (p₀ : ℤ) →
  --   Machine.Le lo₀ p₀ →
  --   Machine.Le p₀ hi₀ →
  --   Contract.given (running lo₀ hi₀ p₀) (tick lo₀ hi₀ p₀ (Machine.Fits lo₀ hi₀))
  proof_tick : Code.Goal_tick
  proof_tick lo₀ hi₀ h₂ h₃ p₀ h₅ h₆ = ?
  $ vox model timers.ml --goal terminal --cases 0
  -- abbrev pub Goal_terminal : Type 0
  -- Goal_terminal = (p₀ : Bool) → terminal p₀ ≡ true
  proof_terminal : Code.Goal_terminal
  proof_terminal p₀ = ?
  $ edit timers.antt 'law_close xs)
  > ' 'law_close xs)
  > 
  > proof_terminal : Code.Goal_terminal
  > proof_terminal false = refl
  > proof_terminal true = refl
  > '
  $ edit timers.antt 'from Code ' 'from std.Bool use false, true
  > from Code '
  $ check timers.ml
  Both AnTT kernels checked 8 claims and 12 scheduler claims without axioms.
  timers.ml
       3  running  safety by Vox
       5  start  no direct claim
      10  tick  contract by Vox
      12  left  safety by Vox
      14  update  no direct claim
      17  terminal  exact goal proof_terminal in timers.antt:10
      20  close  author's law law_close in timers.antt:6
      24  done_all  no direct claim
      28  closed  property by Vox
      30  timers  safety by Vox
      34  valid  property by Vox
  tick requires running
  $ restore timers.antt
  $ check timers.ml
  Both AnTT kernels checked 8 claims and 12 scheduler claims without axioms.
  timers.ml
       3  running  safety by Vox
       5  start  no direct claim
      10  tick  contract by Vox
      12  left  safety by Vox
      14  update  no direct claim
      17  terminal  property by Vox
      20  close  author's law law_close in timers.antt:5
      24  done_all  no direct claim
      28  closed  property by Vox
      30  timers  safety by Vox
      34  valid  property by Vox
  tick requires running
  $ run main timers.ml
  running, finished, finished
  $ cp tests/native.ml native.ml
  $ run native timers.ml
  9841 transition lists and 66305 timer positions passed
