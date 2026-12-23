# Freezing badges across teams

Follow [the walkthrough](../../GUIDE.md#how-does-a-worker-use-another-library).
Start in the checkout after [configuring AnTT](../../GUIDE.md#configure-antt-once).

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/teams
vox model roster.ml --using ../records/badge.ml --goal freeze
vox prove roster.ml --using ../records/badge.ml --out checked
vox verify --module roster.ml --using ../records/badge.ml checked
ocamlopt.opt -O3 -I checked checked/aurox.cmx \
  checked/aurox__Parallel.cmx checked/badge.cmx \
  checked/roster.cmx main.ml -o run
./run
```

The [worker](roster.ml) consumes the actual [badge type](../records/badge.mli)
in [its signature](roster.mli). The [client](main.ml)
uses the checked library and caller objects exactly once.
`freeze` returns the results in input order. Every
Boolean returned by `review` or `singles` is true. The
proofs use the [library companion](../records/badge.antt)
and the automatically checked property on a single badge.

From the repository root, `make vox-teams JOBS=4`
[checks the installed command](test.t) and runs
[the native comparisons](tests/native.ml).

[Measure the linked client](../../benchmarks/programs/ROSTER.md).
The caller can retain each frozen badge or ask each worker
for a single answer about a team.
