All libraries of the Guide in one project

  $ . ../test.sh
  $ sh assemble.sh book && chmod -R +w book
  $ cd book
  $ check . --summary
  Target functions with a direct claim
      2 / 3    shapes.ml (built)
               No direct claim for leftmost
      3 / 5    signals.ml (built)
               No direct claim for next, advance
      1 / 2    circuit.ml using polarity.ml (built)
               No direct claim for trip
      1 / 1    polarity.ml (built)
      5 / 5    arrays.ml (built)
      1 / 1    choice.ml (built)
      2 / 2    counter.ml (built)
      7 / 7    cursor.ml (built)
      1 / 1    pair.ml (built)
      6 / 6    samples.ml (built)
      7 / 7    adjust.ml (built)
      1 / 1    share.ml (built)
      3 / 3    window.ml (built)
      1 / 2    fan.ml using wire.ml (built)
               No direct claim for drive
      1 / 2    lamp.ml using wire.ml (built)
               No direct claim for drive
      3 / 3    sensor.ml (built)
      1 / 1    wire.ml (built)
      2 / 6    channel.ml (built)
               No direct claim for usable, value, present, prefer
      2 / 4    pack.ml (built)
               No direct claim for ready, contents
      2 / 2    cell.ml (built)
      7 / 7    lookup.ml (built)
      4 / 4    readings.ml (built)
      5 / 5    counts.ml (built)
      3 / 3    index.ml (built)
      6 / 6    rate.ml (built)
      3 / 3    catalog.ml using shelf.ml (built)
      4 / 4    dispatch.ml using shelf.ml (built)
      6 / 6    shelf.ml (built)
      7 / 13   badge.ml (built)
               No direct claim for issue, active, admitted, owner, owners, denied
      2 / 4    album.ml (built)
               No direct claim for complete, render
      2 / 8    pipeline.ml (built)
               No direct claim for map, same_length, twice, invert, inverted, defaults
      1 / 4    columns.ml (built)
               No direct claim for same_length, aligned, join
      4 / 9    inbox.ml (built)
               No direct claim for ready, supplied, map, heads, wrap
      8 / 11   timers.ml (built)
               No direct claim for start, update, done_all
      6 / 6    batches.ml (built)
      4 / 5    duals.ml (built)
               No direct claim for fits
      3 / 3    roster.ml using badge.ml (built)
      3 / 5    decoder.ml (built)
               No direct claim for decode, encode
      2 / 2    gauge.ml (built)
      2 / 2    survey.ml using gauge.ml (built)
      6 / 6    band.ml (built)
      8 / 8    quota.ml (built)
      6 / 6    bins.ml (built)
      7 / 7    rgb.ml (built)
  161 of 201 target functions have a direct claim.
  Generated claims 138, hand proofs 10, author's laws 24.
  Counts exclude scheduler claims and provider copies.
  Omit --summary for the claims, assumptions and proof locations.
  $ run main .
  3 level 0 fan false lamp false
  1 level 29 fan false lamp false
  8 level 30 fan true lamp true

A hole in one proof stops the whole project, and only three modules depend on it

  $ edit wire.antt 'law_level true = refl' 'law_level true = ?'
  $ check . --summary
  wire.antt:6:18: V302 Unfinished AnTT goal ? in `law_level`
    ⊢ level (level true) ≡ true  (computed: true ≡ true)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore wire.antt
  $ echo '-- A note in the shared proof.' >> wire.antt
  $ vox check . --json | tr ',{' '\n\n' | grep -c '"reused": *false'
  3
