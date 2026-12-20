# A stock library with two clients

[Write both sides from scratch](../../GUIDE.md#what-if-another-team-owns-the-library)
or use a checkout with [AnTT configured](../../GUIDE.md#configure-antt-once).

```sh
export PATH="$PWD/aurox:$PATH"
cd examples/dispatch
vox model shelf.ml --goal take
vox model catalog.ml --using shelf.ml
vox prove catalog.ml --using shelf.ml --out catalog-proof
vox verify --module catalog.ml --using shelf.ml catalog-proof
vox prove dispatch.ml --using shelf.ml --out dispatch-proof
dir=$(vox build . -j 4) &&
vox verify --project . "$dir" &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o ship &&
./ship
```

```text
ink, 3 left
paper unavailable
clips, 0 left
```

The [stock library](shelf.ml) requires a valid position to read
and a positive count to ship. The [signature](shelf.mli) names
the result condition on the new count. [The first author](shelf.antt)
completes the generated safety goal on the read. The
[catalog](catalog.ml) handles absent products. [Its author](catalog.antt)
also proves an equality for a product of any type. The
[dispatch worker](dispatch.ml) checks its own calls to both
operations and rejects invalid stock in input order.

## Break a call

Save the following in `wrong.ml`.

```ocaml
let ready n = n >= 0
let reserve n = if ready n then Some (Shelf.ship n) else None
```

Run `vox diagnose wrong.ml --using shelf.ml --run`.
The local guard permits zero. The compiled library's `ready`
predicate rejects it. The call can still execute outside a
verified program and return a negative count.

## Replace the library

Set `let ship stock = if stock = 1 then 0 else stock - 1` in
`shelf.ml`. `vox verify --project .` should flag the change.
Run `vox build . --json` and check `built`. Both pairs need
rechecking because the proofs can unfold the selected library.
Only one copy of the library goes into `link.args0`. See
[how the contract travels](../../ARCHITECTURE.md#machine-calls-across-files).

From the repository root run `make vox-dispatch JOBS=4`.
The [installed test](check.py) compares direct and checked
native objects and runs both providers and both clients at
four domain capacities.

[Compare both calls](../../benchmarks/programs/IMPORTS.md)
on the same input of 262,144 counts. The direct loop calls
the same stock library as the parallel client.
