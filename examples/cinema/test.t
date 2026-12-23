Join a selected provider to an ordinary verified client.

  $ . ../test.sh
  $ check player.ml --using timeline.ml
  Both AnTT kernels checked 5 claims without axioms.
  timeline.ml
       6  valid  safety by Vox
       7  at_end (private)  safety by Vox
       9  follows  safety by Vox
      12  advance  contract by Vox, rule for callers by Vox
  Timeline selects advance. Checked source includes valid, at_end, follows, advance.
    Export display at interface line 1 is outside the proof.
    Export trace at interface line 2 is outside the proof.
    Export valid at interface line 3 is included.
    Export follows at interface line 4 is included.
    Export advance at interface line 5 is included.
    display at line 3 is outside the proof.
    trace at line 4 is outside the proof.
  advance requires valid ensures follows
  Both AnTT kernels checked 2 claims without axioms.
  player.ml
       1  next  safety by Vox
       5  wraps  property by Vox
  Relies on the rules of Timeline.advance. Each library has its own proof.
  Timeline selects advance. Checked source includes valid, at_end, follows, advance.
    Export display at interface line 1 is outside the proof.
    Export trace at interface line 2 is outside the proof.
    Export valid at interface line 3 is included.
    Export follows at interface line 4 is included.
    Export advance at interface line 5 is included.
    display at line 3 is outside the proof.
    trace at line 4 is outside the proof.
  $ check player.ml --using timeline.ml --summary
  Target functions with a direct claim
      4 / 6    timeline.ml (reused)
               Timeline selects advance. Checked source includes valid, at_end, follows, advance.
                 Export display at interface line 1 is outside the proof.
                 Export trace at interface line 2 is outside the proof.
                 Export valid at interface line 3 is included.
                 Export follows at interface line 4 is included.
                 Export advance at interface line 5 is included.
                 display at line 3 is outside the proof.
                 trace at line 4 is outside the proof.
               No direct claim for display, trace
      2 / 2    player.ml using timeline.ml (reused)
               Timeline selects advance. Checked source includes valid, at_end, follows, advance.
                 Export display at interface line 1 is outside the proof.
                 Export trace at interface line 2 is outside the proof.
                 Export valid at interface line 3 is included.
                 Export follows at interface line 4 is included.
                 Export advance at interface line 5 is included.
                 display at line 3 is outside the proof.
                 trace at line 4 is outside the proof.
  6 of 8 target functions have a direct claim.
  Generated claims 7, hand proofs 0, author's laws 0.
  Counts exclude scheduler claims and provider copies.
  Omit --summary for the claims, assumptions and proof locations.
  $ run main 'player.ml --using timeline.ml'
  frame 5
  frame 0
  no frame
  frame 0
  $ cp tests/native.ml native.ml
  $ run native 'player.ml --using timeline.ml'
  66355 frame checks passed
  $ edit player.ml '@@vox.check]
  > ' '@@vox.check]
  > 
  > let log frame = Timeline.trace frame
  > '
  $ check player.ml --using timeline.ml
  player.ml:11:17: V301 Timeline.trace is exported but outside the proof. Include it in Timeline before calling it
  [1]
  $ restore player.ml
  $ edit player.ml 'Timeline.valid frame last' 'frame >= 0'
  $ vox diagnose player.ml --using timeline.ml --run
  player.ml:2:27: V110 next with frame = 0, last = -1 fails because the call to Timeline.advance requires Timeline.valid(0, -1). Native test Timeline.valid returned false. Native call produced Some (1).
  [1]
  $ restore player.ml
  $ edit timeline.mli 'trace : int -> int' 'trace : int -> int [@@vox.law]'
  $ check player.ml --using timeline.ml
  timeline.mli:2:24: V201 a Vox annotation on trace is outside the selection. Include it with [@@@vox.only trace]
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore timeline.mli
  $ edit timeline.ml 'last then 0' 'last then 1'
  $ check player.ml --using timeline.ml
  timeline.ml:13:3: V110 advance with frame = 0, last = 0 fails because the result violates follows(0, 0, 1).
  The model found a counterexample.
  [1]
